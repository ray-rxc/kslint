import SwiftSyntax

/// #if / #else / #endif 블록 안의 코드가 추가 들여쓰기되면 위반
public struct IfDefIndentRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let lines = source.components(separatedBy: "\n")
        var violations: [Violation] = []
        var i = 0
        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if !(trimmed.hasPrefix("#if ") || trimmed.hasPrefix("#if\t") || trimmed == "#if" ||
                trimmed.hasPrefix("#elseif ") || trimmed == "#else") { i += 1; continue }
            let directiveIndent = leadingSpaces(lines[i])
            i += 1
            // #if 블록 안의 코드 검사
            while i < lines.count {
                let inner = lines[i].trimmingCharacters(in: .whitespaces)
                if inner.hasPrefix("#endif") || inner.hasPrefix("#else") || inner.hasPrefix("#elseif") { break }
                // 빈 줄, 주석은 무시
                if inner.isEmpty { i += 1; continue }
                let indent = leadingSpaces(lines[i])
                if indent > directiveIndent {
                    violations.append(Violation(
                        line: i + 1,
                        message: "#if block: no extra indentation (Xcode style), expected \(directiveIndent) spaces, got \(indent)"))
                }
                i += 1
            }
            // #else/#elseif는 다음 루프에서 처리
        }
        return violations
    }

    private func leadingSpaces(_ line: String) -> Int {
        var count = 0
        for ch in line {
            if ch == " " { count += 1 }
            else if ch == "\t" { count += 4 }
            else { break }
        }
        return count
    }
}
