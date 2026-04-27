import SwiftSyntax

/// // MARK: 위에 빈 줄 필수, 아래 빈 줄 금지
public struct MarkBlankLineRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let lines = source.components(separatedBy: "\n")
        var violations: [Violation] = []
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !(trimmed.hasPrefix("// MARK:")) { continue }
            // 위에 빈 줄 필수 (파일 첫 줄이거나 { 바로 다음은 제외)
            if i > 0 {
                let prev = lines[i - 1].trimmingCharacters(in: .whitespaces)
                if !prev.isEmpty && !prev.hasSuffix("{") {
                    violations.append(Violation(line: i + 1, message: "blank line required before // MARK:"))
                }
            }
            // 아래 빈 줄 금지 (다음 비어있지 않은 줄이 MARK이면 허용)
            if i + 1 < lines.count, lines[i + 1].trimmingCharacters(in: .whitespaces).isEmpty {
                // 빈 줄 다음의 첫 비어있지 않은 줄 확인
                var next = i + 2
                while next < lines.count && lines[next].trimmingCharacters(in: .whitespaces).isEmpty { next += 1 }
                let nextIsAlsoMark = next < lines.count && lines[next].trimmingCharacters(in: .whitespaces).hasPrefix("// MARK:")
                if !nextIsAlsoMark {
                    violations.append(Violation(line: i + 2, message: "no blank line after // MARK:"))
                }
            }
        }
        return violations
    }
}
