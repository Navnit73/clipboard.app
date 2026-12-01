import Foundation

struct TestFailure: Error, CustomStringConvertible {
    let message: String
    let file: String
    let line: UInt
    var description: String { "\(URL(fileURLWithPath: file).lastPathComponent):\(line): \(message)" }
}

func expect(
    _ condition: @autoclosure () throws -> Bool,
    _ message: @autoclosure () -> String = "Expectation failed",
    file: String = #filePath,
    line: UInt = #line
) throws {
    if !(try condition()) {
        throw TestFailure(message: message(), file: file, line: line)
    }
}

func expectEqual<T: Equatable>(
    _ actual: T,
    _ expected: T,
    _ message: @autoclosure () -> String = "",
    file: String = #filePath,
    line: UInt = #line
) throws {
    if actual != expected {
        let prefix = message().isEmpty ? "" : "\(message()) — "
        throw TestFailure(message: "\(prefix)expected \(expected), got \(actual)", file: file, line: line)
    }
}

struct TestCase {
    let name: String
    let body: @Sendable () throws -> Void
}

protocol TestSuite {
    static var suiteName: String { get }
    static var tests: [TestCase] { get }
}

func registeredTestSuites() -> [any TestSuite.Type] {
    [
        ContentUtilsTests.self,
        ClipStoreTests.self,
        SettingsStoreTests.self,
        ThemeTests.self,
        CapturePrivacyTests.self,
        PasteQueueExportTests.self,
        SystemServicesTests.self,
        SmartFeaturesTests.self,
        SmartServicesTests.self,
    ]
}

#if CLIPDOCK_STANDALONE_TESTS
@main
enum ClipDockTestRunner {
    static func main() {
        var passed = 0
        var failed = 0

        for suite in registeredTestSuites() {
            print("Suite: \(suite.suiteName)")
            for test in suite.tests {
                do {
                    try test.body()
                    passed += 1
                    print("  PASS \(test.name)")
                } catch {
                    failed += 1
                    print("  FAIL \(test.name): \(error)")
                }
            }
        }

        print("\nExecuted \(passed + failed) tests: \(passed) passed, \(failed) failed.")
        if failed > 0 {
            Foundation.exit(1)
        }
    }
}
#elseif canImport(XCTest)
import XCTest

final class ClipDockXCTests: XCTestCase {
    func testAllSuites() throws {
        for suite in registeredTestSuites() {
            for test in suite.tests {
                do {
                    try test.body()
                } catch {
                    XCTFail("\(suite.suiteName).\(test.name): \(error)")
                }
            }
        }
    }
}
#endif
