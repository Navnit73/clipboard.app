import Foundation
import Vision

public enum OCRService {
    /// Synchronous Vision text recognition (safe to invoke from a background utility task or unit test).
    public static func recognizeTextSync(at imageURL: URL) throws -> String? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(url: imageURL, options: [:])
        try handler.perform([request])

        let observations = request.results ?? []
        let lines = observations.compactMap { $0.topCandidates(1).first?.string }
        let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : ContentUtils.truncateUTF8(joined)
    }

    /// Runs OCR at low utility priority so foreground typing/UI never stalls.
    public static func recognizeText(at imageURL: URL) async -> String? {
        await Task.detached(priority: .utility) {
            try? recognizeTextSync(at: imageURL)
        }.value
    }
}
