import SwiftSyntax

public struct WrapParamsRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let visitor = WrapParamsVisitor(viewMode: .sourceAccurate)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class WrapParamsVisitor: SyntaxVisitor {

    var violations: [Violation] = []

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        checkParams(node.signature.parameterClause.parameters)
        return .visitChildren
    }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        checkParams(node.signature.parameterClause.parameters)
        return .visitChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        checkArgs(node.arguments)
        return .visitChildren
    }

    private let maxLineLength = 120

    // MARK: - Parameters (declarations)
    private func checkParams(_ params: FunctionParameterListSyntax) {
        guard params.count >= 1 else { return }
        let conv = converter(for: params.first!)
        let locs = params.map { $0.startLocation(converter: conv) }
        let firstLine = locs[0].line
        let firstCol = locs[0].column

        if params.count >= 3 {
            let allSameLine = locs.allSatisfy { $0.line == firstLine }
            if allSameLine {
                violations.append(Violation(line: firstLine, message: "wrap parameters: \(params.count) params should be on separate lines"))
            } else {
                checkAlignment(locs: locs,
                               expectedCol: firstCol,
                               kind: "parameter")
            }
        } else {
            if locs.contains(where: { $0.line != firstLine }) {
                let oneLineLen = firstCol - 1 + params.map { $0.trimmedDescription }.joined(separator: ", ").count + 1
                if !(oneLineLen <= maxLineLength) { return }
                violations.append(Violation(line: firstLine, message: "keep parameters on one line when 2 or fewer"))
            }
        }
    }

    // MARK: - Arguments (call sites)
    private func checkArgs(_ args: LabeledExprListSyntax) {
        guard args.count >= 1 else { return }
        let conv = converter(for: args.first!)
        let locs = args.map { $0.startLocation(converter: conv) }
        let firstLine = locs[0].line
        let firstCol = locs[0].column

        if args.count >= 3 {
            let allSameLine = locs.allSatisfy { $0.line == firstLine }
            if allSameLine {
                violations.append(Violation(line: firstLine, message: "wrap arguments: \(args.count) args should be on separate lines"))
            } else {
                checkAlignment(locs: locs,
                               expectedCol: firstCol,
                               kind: "argument")
            }
        } else {
            if locs.contains(where: { $0.line != firstLine }) {
                let oneLineLen = firstCol - 1 + args.map { $0.trimmedDescription }.joined(separator: ", ").count + 1
                if !(oneLineLen <= maxLineLength) { return }
                violations.append(Violation(line: firstLine, message: "keep arguments on one line when 2 or fewer"))
            }
        }
    }

    // MARK: - Alignment check
    private func checkAlignment(locs: [SourceLocation],
                                expectedCol: Int,
                                kind: String) {
        // 2번째부터 첫 번째 컬럼과 동일해야 함
        for (i, loc) in locs.enumerated() where i > 0 {
            if loc.column != expectedCol {
                violations.append(Violation(line: loc.line, message: "\(kind) alignment: expected column \(expectedCol), got \(loc.column)"))
            }
        }
    }

    private func converter(for node: some SyntaxProtocol) -> SourceLocationConverter {
        .init(fileName: "", tree: node.root)
    }
}
