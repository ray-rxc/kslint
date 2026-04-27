import SwiftSyntax

public struct ClassBlankLineRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let visitor = ClassBlankLineVisitor(source: source)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class ClassBlankLineVisitor: SyntaxVisitor {

    let lines: [String]
    var violations: [Violation] = []

    init(source: String) {
        self.lines = source.components(separatedBy: "\n")
        super.init(viewMode: .sourceAccurate)
    }

    // class → 빈 줄 필수
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        checkBrace(node.memberBlock.leftBrace,
                   requireBlank: true,
                   kind: "class")
        return .visitChildren
    }

    // struct → 빈 줄 금지
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        checkBrace(node.memberBlock.leftBrace,
                   requireBlank: false,
                   kind: "struct")
        return .visitChildren
    }

    // enum → 빈 줄 금지
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        checkBrace(node.memberBlock.leftBrace,
                   requireBlank: false,
                   kind: "enum")
        return .visitChildren
    }

    // protocol → 빈 줄 금지
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        checkBrace(node.memberBlock.leftBrace,
                   requireBlank: false,
                   kind: "protocol")
        return .visitChildren
    }

    // extension → 빈 줄 금지
    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        checkBrace(node.memberBlock.leftBrace,
                   requireBlank: false,
                   kind: "extension")
        return .visitChildren
    }

    private func checkBrace(_ brace: TokenSyntax,
                            requireBlank: Bool,
                            kind: String) {
        let braceLine = brace.startLocation(converter: .init(fileName: "", tree: brace.root)).line
        let nextLineIdx = braceLine // 0-indexed for next line
        if !(nextLineIdx < lines.count) { return }
        let isEmpty = lines[nextLineIdx].trimmingCharacters(in: .whitespaces).isEmpty

        if requireBlank && !isEmpty {
            violations.append(Violation(line: braceLine, message: "\(kind): blank line required after opening brace"))
        } else if !requireBlank && isEmpty {
            violations.append(Violation(line: braceLine, message: "\(kind): no blank line allowed after opening brace"))
        }
    }
}
