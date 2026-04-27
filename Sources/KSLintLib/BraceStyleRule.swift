import SwiftSyntax

public struct BraceStyleRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let lines = source.components(separatedBy: "\n")
        var violations: [Violation] = []
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !(trimmed == "{" || trimmed == "{}") { continue }
            if !(trimmed == "{") { continue }
            if !(i > 0) { continue }
            let prev = lines[i - 1].trimmingCharacters(in: .whitespaces)
            // 빈 줄 뒤의 { 는 무시 (별도 블록)
            if !(!prev.isEmpty) { continue }
            // 이미 { 로 끝나는 줄 뒤의 { 는 무시
            if !(!prev.hasSuffix("{")) { continue }
            // 주석 뒤의 { 는 무시
            if !(!prev.hasPrefix("//")) { continue }
            // #if / #else / #endif 뒤의 { 는 무시
            if !(!prev.hasPrefix("#")) { continue }
            violations.append(Violation(line: i + 1, message: "opening brace should be on the same line (K&R style)"))
        }
        return violations
    }
}
