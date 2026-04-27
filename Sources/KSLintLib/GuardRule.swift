import SwiftSyntax

public struct GuardRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let visitor = GuardVisitor(viewMode: .sourceAccurate)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class GuardVisitor: SyntaxVisitor {

    var violations: [Violation] = []

    // func / init / subscript / deinit
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if let body = node.body { checkBody(body) }
        return .visitChildren
    }
    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        if let body = node.body { checkBody(body) }
        return .visitChildren
    }
    override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        if let body = node.body { checkBody(body) }
        return .visitChildren
    }
    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        if let accessor = node.accessorBlock {
            checkAccessorBlock(accessor)
        }
        return .visitChildren
    }

    // computed var
    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        for binding in node.bindings {
            if let accessor = binding.accessorBlock {
                checkAccessorBlock(accessor)
            }
        }
        return .visitChildren
    }

    // closure
    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        checkStatements(node.statements)
        return .visitChildren
    }

    // while / for / repeat / do
    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
        checkBody(node.body)
        return .visitChildren
    }
    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        checkBody(node.body)
        return .visitChildren
    }
    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
        checkBody(node.body)
        return .visitChildren
    }
    override func visit(_ node: DoStmtSyntax) -> SyntaxVisitorContinueKind {
        checkBody(node.body)
        return .visitChildren
    }

    private func checkAccessorBlock(_ block: AccessorBlockSyntax) {
        switch block.accessors {
        case .getter(let stmts):
            checkStatements(stmts)
        case .accessors(let list):
            for accessor in list {
                if let body = accessor.body {
                    checkStatements(body.statements)
                }
            }
        }
    }

    private func checkBody(_ body: CodeBlockSyntax) {
        checkStatements(body.statements)
    }

    private func checkStatements(_ statements: CodeBlockItemListSyntax) {
        var guardCount = 0
        var pastGuardZone = false

        for (index, stmt) in statements.enumerated() {
            if stmt.item.is(GuardStmtSyntax.self) {
                guardCount += 1
                let line = lineNumber(of: stmt)
                if pastGuardZone {
                    violations.append(Violation(line: line, message: "guard must be at the top of scope; use 'if ... { return/continue/break }' instead"))
                } else if guardCount > 1 {
                    violations.append(Violation(line: line, message: "only one guard allowed per scope; combine with comma, or use 'if' for additional checks"))
                }
            } else {
                if index == 0 {
                    let ifStmt = stmt.item.as(IfExprSyntax.self)
                        ?? stmt.item.as(ExpressionStmtSyntax.self)?.expression.as(IfExprSyntax.self)
                    if let ifStmt, !hasConsecutiveIfEarlyReturn(statements) {
                        checkFirstIfForGuard(ifStmt)
                    }
                }
                pastGuardZone = true
            }
        }
    }

    /// 연속 if + early return 패턴 감지 (if a { return x }; if b { return y }; ...)
    private func hasConsecutiveIfEarlyReturn(_ statements: CodeBlockItemListSyntax) -> Bool {
        var count = 0
        for stmt in statements {
            let ifStmt = stmt.item.as(IfExprSyntax.self)
                ?? stmt.item.as(ExpressionStmtSyntax.self)?.expression.as(IfExprSyntax.self)
            if let ifStmt,ifStmt.elseBody == nil,bodyIsEarlyExit(ifStmt.body) {
            count += 1
            }
        }
        return count >= 2
    }

    /// 메서드 첫 줄 if가 early-return이면 guard로 변환 권장
    private func checkFirstIfForGuard(_ ifStmt: IfExprSyntax) {
        // pattern matching (if case) 제외
        let hasPattern = ifStmt.conditions.contains { $0.condition.is(MatchingPatternConditionSyntax.self) }
        if hasPattern { return }

        let hasBinding = ifStmt.conditions.contains { $0.condition.is(OptionalBindingConditionSyntax.self) }

        // 패턴 1: if cond { return/break/continue/throw }
        if ifStmt.elseBody == nil, bodyIsEarlyExit(ifStmt.body) {
            let line = lineNumber(of: ifStmt)
            let sev: Severity = hasBinding ? .notice : .error
            violations.append(Violation(line: line,
                                        message: "use guard with early exit instead of if at top of scope",
                                        severity: sev))
            return
        }
        // 패턴 2: if cond { ... } else { return/break/continue/throw } (if body는 early exit 아닌 경우만)
        if case .codeBlock(let elseBlock) = ifStmt.elseBody,
           bodyIsEarlyExit(elseBlock), !bodyIsEarlyExit(ifStmt.body) {
            let line = lineNumber(of: ifStmt)
            let sev: Severity = hasBinding ? .notice : .error
            violations.append(Violation(line: line,
                                        message: "use guard with early exit instead of if-else at top of scope",
                                        severity: sev))
        }
    }

    private func bodyIsEarlyExit(_ block: CodeBlockSyntax) -> Bool {
        guard block.statements.count == 1, let only = block.statements.first else { return false }
        return only.item.is(ReturnStmtSyntax.self)
            || only.item.is(ThrowStmtSyntax.self)
            || only.item.is(ContinueStmtSyntax.self)
            || only.item.is(BreakStmtSyntax.self)
    }

    private func lineNumber(of node: some SyntaxProtocol) -> Int {
        let loc = node.startLocation(converter: .init(fileName: "", tree: node.root))
        return loc.line
    }
}
