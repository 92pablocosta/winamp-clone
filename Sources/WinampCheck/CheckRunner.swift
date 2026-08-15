import Foundation

/// A minimal check harness.
///
/// This project deliberately does not use XCTest or swift-testing: XCTest ships
/// only with Xcode, and the swift-testing that comes with the Command Line
/// Tools builds but discovers no tests. Rather than depend on a fragile
/// toolchain corner, verification is a plain executable that exits non-zero on
/// failure. It also suits the work: most of what needs checking here is pixel
/// and byte level, and a real program can decode sheets and diff images in ways
/// a test macro cannot.
final class CheckRunner {
    private var failures: [String] = []
    private var passCount = 0
    private var group = ""

    func suite(_ name: String, _ body: () -> Void) {
        group = name
        print("\u{001B}[1m\(name)\u{001B}[0m")
        body()
        group = ""
    }

    func expect(_ condition: Bool, _ message: @autoclosure () -> String) {
        if condition {
            passCount += 1
        } else {
            let text = message()
            failures.append(group.isEmpty ? text : "\(group): \(text)")
            print("  \u{001B}[31mFAIL\u{001B}[0m \(text)")
        }
    }

    func equal<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        expect(actual == expected, "\(label) — expected \(expected), got \(actual)")
    }

    /// Prints a summary and terminates with an appropriate status code.
    func finish() -> Never {
        print("")
        if failures.isEmpty {
            print("\u{001B}[32m\(passCount) checks passed\u{001B}[0m")
            exit(0)
        }
        print("\u{001B}[31m\(failures.count) failed\u{001B}[0m, \(passCount) passed")
        exit(1)
    }
}
