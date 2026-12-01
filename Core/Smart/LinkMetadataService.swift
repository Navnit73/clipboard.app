import Foundation

public struct LinkMetadata: Equatable, Sendable {
    public let title: String?
    public let faviconURL: URL?

    public init(title: String?, faviconURL: URL?) {
        self.title = title
        self.faviconURL = faviconURL
    }
}

/// Strictly opt-in link title & favicon fetcher with SSRF guards and small response caps.
public enum LinkMetadataService {
    private static let titleRegex = try! NSRegularExpression(pattern: #"(?is)<title[^>]*>(.*?)</title>"#)
    private static let iconLinkRegex = try! NSRegularExpression(
        pattern: #"(?is)<link\b[^>]*rel\s*=\s*["'][^"']*icon[^"']*["'][^>]*href\s*=\s*["']([^"']+)["'][^>]*>"#
    )
    private static let iconLinkAltRegex = try! NSRegularExpression(
        pattern: #"(?is)<link\b[^>]*href\s*=\s*["']([^"']+)["'][^>]*rel\s*=\s*["'][^"']*icon[^"']*["'][^>]*>"#
    )

    public static func isSafeRemoteURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), (scheme == "http" || scheme == "https"),
              let host = url.host?.lowercased(), !host.isEmpty
        else { return false }

        if host == "localhost" || host.hasSuffix(".local") || host == "::1" || host == "[::1]" {
            return false
        }
        // Block loopback, link-local, and RFC1918 private IPv4 ranges.
        let parts = host.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4 {
            let (a, b) = (parts[0], parts[1])
            if a == 127 || a == 10 || a == 0 { return false }
            if a == 169 && b == 254 { return false }
            if a == 192 && b == 168 { return false }
            if a == 172 && (16...31).contains(b) { return false }
        }
        return true
    }

    public static func parseHTML(_ html: String, baseURL: URL) -> LinkMetadata {
        let sample = html.count > 65_536 ? String(html.prefix(65_536)) : html
        let range = NSRange(sample.startIndex..<sample.endIndex, in: sample)

        var title: String?
        if let m = titleRegex.firstMatch(in: sample, range: range),
           let r = Range(m.range(at: 1), in: sample) {
            let cleaned = decodeEntities(String(sample[r]))
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            if !cleaned.isEmpty { title = String(cleaned.prefix(160)) }
        }

        var faviconURL: URL?
        if let m = iconLinkRegex.firstMatch(in: sample, range: range) ?? iconLinkAltRegex.firstMatch(in: sample, range: range),
           let r = Range(m.range(at: 1), in: sample) {
            let href = String(sample[r]).trimmingCharacters(in: .whitespacesAndNewlines)
            faviconURL = URL(string: href, relativeTo: baseURL)?.absoluteURL
        } else if let scheme = baseURL.scheme, let host = baseURL.host {
            faviconURL = URL(string: "\(scheme)://\(host)/favicon.ico")
        }

        return LinkMetadata(title: title, faviconURL: faviconURL)
    }

    public static func fetch(for url: URL) async -> LinkMetadata? {
        guard isSafeRemoteURL(url) else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 4.0
        req.setValue("ClipDock/1.1", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty
        else { return nil }

        let capped = data.prefix(262_144)
        guard let html = String(data: capped, encoding: .utf8) ?? String(data: capped, encoding: .isoLatin1) else {
            return nil
        }
        return parseHTML(html, baseURL: http.url ?? url)
    }

    private static func decodeEntities(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&ndash;", with: "–")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }
}
