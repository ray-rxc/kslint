import Foundation
import SwiftParser
import SwiftSyntax

public func fixTrailingWhitespace(_ source: String) -> String {
    source.split(separator: "\n", omittingEmptySubsequences: false)
        .map { line in
            var s = String(line)
            while s.last == " " || s.last == "\t" { s.removeLast() }
            return s
        }
        .joined(separator: "\n")
}

public func fixClassBlankLine(_ source: String) -> String {
    let tree = Parser.parse(source: source)
    var lines = source.components(separatedBy: "\n")
    let visitor = ClassBraceCollector(viewMode: .sourceAccurate)
    visitor.walk(tree)
    for braceLine in visitor.nonClassBraceLines.sorted().reversed() {
        let nextIdx = braceLine
        if !(nextIdx < lines.count) { continue }
        if lines[nextIdx].trimmingCharacters(in: .whitespaces).isEmpty {
            lines.remove(at: nextIdx)
        }
    }
    for braceLine in visitor.classBraceLines.sorted().reversed() {
        let nextIdx = braceLine
        if !(nextIdx < lines.count) { continue }
        if !lines[nextIdx].trimmingCharacters(in: .whitespaces).isEmpty {
            lines.insert("", at: nextIdx)
        }
    }
    return lines.joined(separator: "\n")
}

private final class ClassBraceCollector: SyntaxVisitor {

    var classBraceLines: [Int] = []
    var nonClassBraceLines: [Int] = []
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        classBraceLines.append(braceLineOf(node.memberBlock.leftBrace))
        return .visitChildren
    }
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        nonClassBraceLines.append(braceLineOf(node.memberBlock.leftBrace))
        return .visitChildren
    }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        nonClassBraceLines.append(braceLineOf(node.memberBlock.leftBrace))
        return .visitChildren
    }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        nonClassBraceLines.append(braceLineOf(node.memberBlock.leftBrace))
        return .visitChildren
    }
    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        nonClassBraceLines.append(braceLineOf(node.memberBlock.leftBrace))
        return .visitChildren
    }
    private func braceLineOf(_ brace: TokenSyntax) -> Int {
        brace.startLocation(converter: .init(fileName: "", tree: brace.root)).line
    }
}

public func fixImportSort(_ source: String) -> String {
    var lines = source.components(separatedBy: "\n")
    var importStart: Int?
    var importEnd: Int?
    for (i, line) in lines.enumerated() {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("import ") {
            if importStart == nil { importStart = i }
            importEnd = i
        } else if trimmed.isEmpty {
            if importStart != nil { continue }
        } else if importStart != nil {
            break
        }
    }
    if let start = importStart,let end = importEnd,start < end {
    let importLines = lines[start ... end].filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("import ") }
    let sorted = importLines.sorted()
    if importLines == sorted { return source }
    var importIdx = 0
    for i in start ... end {
        if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("import ") {
            lines[i] = sorted[importIdx]
            importIdx += 1
        }
    }
    return lines.joined(separator: "\n")
    } else {return source
    }
}

public func fixBraceStyle(_ source: String) -> String {
    var lines = source.components(separatedBy: "\n")
    var i = 1
    while i < lines.count {
        let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
        if !(trimmed == "{") { i += 1; continue }
        let prev = lines[i - 1].trimmingCharacters(in: .whitespaces)
        if !(!prev.isEmpty) || !(!prev.hasSuffix("{")) || !(!prev.hasPrefix("//")) || !(!prev.hasPrefix("#")) { i += 1; continue }
        lines[i - 1] = lines[i - 1].replacingOccurrences(of: "\\s+$",
                                                         with: "",
                                                         options: .regularExpression) + " {"
        lines.remove(at: i)
    }
    return lines.joined(separator: "\n")
}

public func fixIfDefIndent(_ source: String) -> String {
    var lines = source.components(separatedBy: "\n")
    var i = 0
    while i < lines.count {
        let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
        if !(trimmed.hasPrefix("#if ") || trimmed.hasPrefix("#if\t") || trimmed == "#if" ||
            trimmed.hasPrefix("#elseif ") || trimmed == "#else") { i += 1; continue }
        let directiveIndent = lines[i].prefix(while: { $0 == " " }).count
        i += 1
        while i < lines.count {
            let inner = lines[i].trimmingCharacters(in: .whitespaces)
            if inner.hasPrefix("#endif") || inner.hasPrefix("#else") || inner.hasPrefix("#elseif") { break }
            if inner.isEmpty { i += 1; continue }
            let currentIndent = lines[i].prefix(while: { $0 == " " }).count
            if currentIndent > directiveIndent {
                let excess = currentIndent - directiveIndent
                let removeCount = min(excess, 4)
                lines[i] = String(lines[i].dropFirst(removeCount))
            }
            i += 1
        }
    }
    return lines.joined(separator: "\n")
}

public func fixContinuationIndent(_ source: String) -> String {
    var lines = source.components(separatedBy: "\n")
    var i = 0
    while i < lines.count - 1 {
        let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
        if !(trimmed.hasSuffix("=")) || !(trimmed.hasPrefix("let ") || trimmed.hasPrefix("var ")
                  || trimmed.contains(" let ") || trimmed.contains(" var ")) { i += 1; continue }
        let nextTrimmed = lines[i + 1].trimmingCharacters(in: .whitespaces)
        if !(!nextTrimmed.isEmpty) { i += 1; continue }
        lines[i] = lines[i] + " " + nextTrimmed
        lines.remove(at: i + 1)
    }
    return lines.joined(separator: "\n")
}

public func fixMarkBlankLine(_ source: String) -> String {
    var lines = source.components(separatedBy: "\n")
    var i = 0
    while i < lines.count - 1 {
        if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("// MARK:"),
           lines[i + 1].trimmingCharacters(in: .whitespaces).isEmpty {
            lines.remove(at: i + 1)
        } else {
            i += 1
        }
    }
    for i in stride(from: lines.count - 1,
                    through: 1,
                    by: -1) {
        let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
        if !(trimmed.hasPrefix("// MARK:")) { continue }
        let prev = lines[i - 1].trimmingCharacters(in: .whitespaces)
        if !prev.isEmpty && !prev.hasSuffix("{") {
            lines.insert("", at: i)
        }
    }
    return lines.joined(separator: "\n")
}

// MARK: - Guard-to-If Fix (SyntaxRewriter)
public func fixGuardToIf(_ source: String) -> String {
    let tree = Parser.parse(source: source)
    let rewriter = GuardToIfRewriter(viewMode: .sourceAccurate)
    let newTree = rewriter.rewrite(tree)
    return newTree.description
}

private final class GuardToIfRewriter: SyntaxRewriter {

    override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
        let node = super.visit(node)
        var guardCount = 0
        var pastGuardZone = false
        var violationIndices: [Int] = []
        for (idx, item) in node.enumerated() {
            if item.item.is(GuardStmtSyntax.self) {
                guardCount += 1
                if pastGuardZone || guardCount > 1 { violationIndices.append(idx) }
            } else {
                pastGuardZone = true
            }
        }
        if violationIndices.isEmpty { return node }

        var items = Array(node)
        for vi in violationIndices.reversed() {
            guard let guardStmt = items[vi].item.as(GuardStmtSyntax.self) else { continue }
            let hasBinding = guardStmt.conditions.contains { $0.condition.is(OptionalBindingConditionSyntax.self) }

            if hasBinding {
                let remaining = Array(items[(vi + 1)...])
                let thenBody = CodeBlockSyntax(
                    leftBrace: .leftBraceToken(leadingTrivia: .spaces(1)),
                    statements: CodeBlockItemListSyntax(remaining),
                    rightBrace: .rightBraceToken(leadingTrivia: guardStmt.leadingTrivia)
                )
                // else 분기 유지: guard의 else body를 그대로 사용
                let elseBody = CodeBlockSyntax(
                    leftBrace: .leftBraceToken(leadingTrivia: .spaces(1)),
                    statements: guardStmt.body.statements,
                    rightBrace: .rightBraceToken(leadingTrivia: guardStmt.leadingTrivia)
                )
                let ifExpr = IfExprSyntax(
                    leadingTrivia: items[vi].leadingTrivia,
                    ifKeyword: .keyword(.if, trailingTrivia: .spaces(1)),
                    conditions: ConditionElementListSyntax(
                        guardStmt.conditions.map { $0.with(\.trailingTrivia, []) }
                    ),
                    body: thenBody,
                    elseKeyword: .keyword(.else,
                                          leadingTrivia: .spaces(1),
                                          trailingTrivia: []),
                    elseBody: .codeBlock(elseBody)
                )
                items.removeSubrange(vi...)
                items.append(CodeBlockItemSyntax(item: .expr(ExprSyntax(ifExpr))))
            } else {
                let conditions = guardStmt.conditions.map { $0.condition.trimmedDescription }
                let negated = conditions.count == 1
                    ? "!(\(conditions[0]))"
                    : conditions.map { "!(\($0))" }.joined(separator: " || ")
                let elseBody = guardStmt.body.statements.trimmedDescription
                let src = "if \(negated) { \(elseBody) }"
                let parsed = Parser.parse(source: src).statements.first!
                var newItem = CodeBlockItemSyntax(item: parsed.item)
                newItem = newItem.with(\.leadingTrivia, items[vi].leadingTrivia)
                items[vi] = newItem
            }
        }
        return CodeBlockItemListSyntax(items)
    }
}

// MARK: - Wrap Params Fix (SyntaxRewriter)
public func fixWrapParams(_ source: String) -> String {
    var current = source
    for _ in 0 ..< 10 {
        let tree = Parser.parse(source: current)
        let rewriter = WrapParamsRewriter(viewMode: .sourceAccurate)
        let result = rewriter.rewrite(tree).description
        if result == current { break }
        current = result
    }
    return current
}

private final class WrapParamsRewriter: SyntaxRewriter {

    let maxLineLength = 120

    override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax {
        var node = super.visit(node).cast(FunctionDeclSyntax.self)
        let params = node.signature.parameterClause.parameters
        if !(params.count >= 1) { return DeclSyntax(node) }
        let conv = SourceLocationConverter(fileName: "", tree: node.root)
        let locs = params.map { $0.startLocation(converter: conv) }
        let firstLine = locs[0].line
        let firstCol = locs[0].column

        if params.count >= 3 && locs.allSatisfy({ $0.line == firstLine }) {
            var clause = node.signature.parameterClause
            clause.parameters = wrapAfterFirst(params: params, alignCol: firstCol)
            clause.rightParen = clause.rightParen.with(\.leadingTrivia, [])
            var sig = node.signature
            sig.parameterClause = clause
            node.signature = sig
        } else if params.count <= 2 && locs.contains(where: { $0.line != firstLine }) {
            let joined = params.map { $0.trimmedDescription }.joined(separator: ", ")
            if firstCol - 1 + joined.count + 1 <= maxLineLength {
                var clause = node.signature.parameterClause
                clause.parameters = joinOneLine(params: params)
                clause.rightParen = clause.rightParen.with(\.leadingTrivia, [])
                var sig = node.signature
                sig.parameterClause = clause
                node.signature = sig
            }
        }
        return DeclSyntax(node)
    }

    override func visit(_ node: InitializerDeclSyntax) -> DeclSyntax {
        var node = super.visit(node).cast(InitializerDeclSyntax.self)
        let params = node.signature.parameterClause.parameters
        if !(params.count >= 1) { return DeclSyntax(node) }
        let conv = SourceLocationConverter(fileName: "", tree: node.root)
        let locs = params.map { $0.startLocation(converter: conv) }
        let firstLine = locs[0].line
        let firstCol = locs[0].column

        if params.count >= 3 && locs.allSatisfy({ $0.line == firstLine }) {
            var clause = node.signature.parameterClause
            clause.parameters = wrapAfterFirst(params: params, alignCol: firstCol)
            clause.rightParen = clause.rightParen.with(\.leadingTrivia, [])
            var sig = node.signature
            sig.parameterClause = clause
            node.signature = sig
        } else if params.count <= 2 && locs.contains(where: { $0.line != firstLine }) {
            let joined = params.map { $0.trimmedDescription }.joined(separator: ", ")
            if firstCol - 1 + joined.count + 1 <= maxLineLength {
                var clause = node.signature.parameterClause
                clause.parameters = joinOneLine(params: params)
                clause.rightParen = clause.rightParen.with(\.leadingTrivia, [])
                var sig = node.signature
                sig.parameterClause = clause
                node.signature = sig
            }
        }
        return DeclSyntax(node)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
        var node = super.visit(node).cast(FunctionCallExprSyntax.self)
        let args = node.arguments
        if !(args.count >= 1) { return ExprSyntax(node) }
        if !(node.leftParen != nil) { return ExprSyntax(node) }
        if !(node.rightParen != nil) { return ExprSyntax(node) }
        let conv = SourceLocationConverter(fileName: "", tree: node.root)
        let locs = args.map { $0.startLocation(converter: conv) }
        let firstLine = locs[0].line
        let firstCol = locs[0].column

        if args.count >= 3 && locs.allSatisfy({ $0.line == firstLine }) {
            node.arguments = wrapArgsAfterFirst(args: args, alignCol: firstCol)
            node.rightParen = node.rightParen?.with(\.leadingTrivia, [])
        } else if args.count <= 2 && locs.contains(where: { $0.line != firstLine }) {
            let joined = args.map { $0.trimmedDescription }.joined(separator: ", ")
            if firstCol - 1 + joined.count + 1 <= maxLineLength {
                node.arguments = joinArgsOneLine(args: args)
                node.rightParen = node.rightParen?.with(\.leadingTrivia, [])
            }
        }
        return ExprSyntax(node)
    }

    private func wrapAfterFirst(params: FunctionParameterListSyntax, alignCol: Int) -> FunctionParameterListSyntax {
        let pad = Trivia.newlines(1) + .spaces(alignCol - 1)
        var result: [FunctionParameterSyntax] = []
        for (i, p) in params.enumerated() {
            var param = p.with(\.leadingTrivia, i == 0 ? [] : pad)
            param = param.with(\.trailingComma, i < params.count - 1 ? .commaToken() : nil)
            result.append(param)
        }
        return FunctionParameterListSyntax(result)
    }

    private func joinOneLine(params: FunctionParameterListSyntax) -> FunctionParameterListSyntax {
        var result: [FunctionParameterSyntax] = []
        for (i, p) in params.enumerated() {
            var param = p.with(\.leadingTrivia, i == 0 ? [] : .spaces(1))
            param = param.with(\.trailingComma, i < params.count - 1 ? .commaToken() : nil)
            result.append(param)
        }
        return FunctionParameterListSyntax(result)
    }

    private func wrapArgsAfterFirst(args: LabeledExprListSyntax, alignCol: Int) -> LabeledExprListSyntax {
        let pad = Trivia.newlines(1) + .spaces(alignCol - 1)
        var result: [LabeledExprSyntax] = []
        for (i, a) in args.enumerated() {
            var arg = a.with(\.leadingTrivia, i == 0 ? [] : pad)
            arg = arg.with(\.trailingComma, i < args.count - 1 ? .commaToken() : nil)
            result.append(arg)
        }
        return LabeledExprListSyntax(result)
    }

    private func joinArgsOneLine(args: LabeledExprListSyntax) -> LabeledExprListSyntax {
        var result: [LabeledExprSyntax] = []
        for (i, a) in args.enumerated() {
            var arg = a.with(\.leadingTrivia, i == 0 ? [] : .spaces(1))
            arg = arg.with(\.trailingComma, i < args.count - 1 ? .commaToken() : nil)
            result.append(arg)
        }
        return LabeledExprListSyntax(result)
    }
}
