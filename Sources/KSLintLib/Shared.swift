import SwiftSyntax

public enum Severity: Sendable {
    case error, notice
}

public struct Violation: Sendable {
    public let line: Int
    public let message: String
    public var severity: Severity

    public init(line: Int,
                message: String,
                severity: Severity = .error) {
        self.line = line
        self.message = message
        self.severity = severity
    }
}

public protocol LintRule {
    func check(tree: SourceFileSyntax,
               source: String,
               filePath: String) -> [Violation]
}
