import SwiftSyntax

/// `let x =` / `var x =` 로 끝나는 줄 금지 — 값이 같은 줄에 시작해야 함
/// continuation line은 할당문과 같은 들여쓰기 레벨 (Xcode 스타일)
public struct ContinuationIndentRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let lines = source.components(separatedBy: "\n")
        var violations: [Violation] = []
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !(trimmed.hasSuffix("=")) || !(trimmed.hasPrefix("let ") || trimmed.hasPrefix("var ")
                      || trimmed.contains(" let ") || trimmed.contains(" var ")) { continue }
            if !(i + 1 < lines.count) { continue }
            let nextTrimmed = lines[i + 1].trimmingCharacters(in: .whitespaces)
            if !(!nextTrimmed.isEmpty) { continue }
            violations.append(Violation(line: i + 1, message: "value must start on the same line as '=', not the next line"))
        }
        return violations
    }
}
