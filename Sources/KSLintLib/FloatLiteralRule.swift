import SwiftSyntax

public struct FloatLiteralRule: LintRule {
    public init() {}
    /// Known framework APIs that take floating-point parameters
    fileprivate static let knownFloatFuncs: [String: Set<String?>] = {
        // funcName → set of param labels (nil = unlabeled)
        var m: [String: Set<String?>] = [:]
        let unlabeled: [(String)] = [
            "padding", "opacity", "cornerRadius", "rotationEffect",
            "scaleEffect", "blur", "shadow", "brightness", "contrast",
            "saturation", "grayscale", "hueRotation",
        ]
        for name in unlabeled { m[name] = [nil] }
        m["frame"] = ["width", "height", "minWidth", "maxWidth", "minHeight", "maxHeight"]
        m["offset"] = ["x", "y"]
        m["position"] = ["x", "y"]
        m["CGRect"] = ["x", "y", "width", "height"]
        m["CGSize"] = ["width", "height"]
        m["CGPoint"] = ["x", "y"]
        m["UIEdgeInsets"] = ["top", "left", "bottom", "right"]
        m["NSEdgeInsets"] = ["top", "left", "bottom", "right"]
        return m
    }()

    private static let floatTypes: Set<String> = ["CGFloat", "Double", "Float"]

    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        // Pass 1: collect function signatures
        let sigCollector = SignatureCollector(viewMode: .sourceAccurate)
        sigCollector.walk(tree)

        // Pass 2: check violations
        let checker = FloatLiteralChecker(viewMode: .sourceAccurate, signatures: sigCollector.signatures)
        checker.walk(tree)
        return checker.violations
    }
}

// MARK: - Pass 1: Collect function signatures
private final class SignatureCollector: SyntaxVisitor {

    /// funcName → [paramLabel/nil → typeName]
    var signatures: [String: [(label: String?, type: String)]] = [:]

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        let name = node.name.text
        let params = node.signature.parameterClause.parameters.map { p -> (String?, String) in
            let label = p.firstName.text == "_" ? nil : p.firstName.text
            let type = p.type.trimmedDescription
            return (label, type)
        }
        signatures[name] = params
        return .visitChildren
    }
}

// MARK: - Pass 2: Check integer literals in float contexts
private final class FloatLiteralChecker: SyntaxVisitor {

    let signatures: [String: [(label: String?, type: String)]]
    var violations: [Violation] = []

    private let floatTypes: Set<String> = ["CGFloat", "Double", "Float"]

    init(viewMode: SyntaxTreeViewMode, signatures: [String: [(label: String?, type: String)]]) {
        self.signatures = signatures
        super.init(viewMode: viewMode)
    }

    // Rule 1: CGFloat(0), Double(1), Float(2)
    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let id = node.calledExpression.as(DeclReferenceExprSyntax.self),
           floatTypes.contains(id.baseName.text) {
            for arg in node.arguments {
                if arg.expression.is(IntegerLiteralExprSyntax.self) {
                    let line = lineNumber(of: arg)
                    violations.append(Violation(line: line, message: "\(id.baseName.text)() with integer literal — use .0 suffix"))
                }
                if let prefix = arg.expression.as(PrefixOperatorExprSyntax.self),
                   prefix.expression.is(IntegerLiteralExprSyntax.self) {
                    let line = lineNumber(of: arg)
                    violations.append(Violation(line: line, message: "\(id.baseName.text)() with integer literal — use .0 suffix"))
                }
            }
        }

        // Rule 3: known API calls — .padding(10), .frame(width: 100)
        if let funcName = extractFuncName(node) {
            let knownParams = FloatLiteralRule.knownFloatFuncs[funcName]
            let sigParams = signatures[funcName]

            for (idx, arg) in node.arguments.enumerated() {
                guard isIntegerLiteral(arg.expression) else { continue }
                let label = arg.label?.text

                // Check known framework APIs
                if let known = knownParams, known.contains(label) {
                    let line = lineNumber(of: arg)
                    violations.append(Violation(line: line, message: ".\(funcName)() float parameter with integer literal — use .0 suffix"))
                    continue
                }

                // Check project function signatures
                if let params = sigParams, idx < params.count {
                    let paramType = params[idx].type
                    if floatTypes.contains(paramType) {
                        let line = lineNumber(of: arg)
                        violations.append(Violation(
                            line: line,
                            message: ".\(funcName)() parameter '\(params[idx].label ?? "_")' is \(paramType) — use .0 suffix"
                        ))
                    }
                }
            }
        }

        return .visitChildren
    }

    // Rule 2: let x: CGFloat = 0
    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let typeAnnotation = node.typeAnnotation,
              floatTypes.contains(typeAnnotation.type.trimmedDescription),
              let init_ = node.initializer else {
            return .visitChildren
        }
        if isIntegerLiteral(init_.value) {
            let line = lineNumber(of: init_)
            violations.append(Violation(
                line: line,
                message: "\(typeAnnotation.type.trimmedDescription) assigned integer literal — use .0 suffix"
            ))
        }
        return .visitChildren
    }

    // Rule 4: return 0 in -> CGFloat function
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard let returnType = node.signature.returnClause?.type.trimmedDescription,
              floatTypes.contains(returnType) else {
            return .visitChildren
        }
        if let body = node.body {
            let returnChecker = ReturnChecker(viewMode: .sourceAccurate, returnType: returnType)
            returnChecker.walk(body)
            violations.append(contentsOf: returnChecker.violations)
        }
        return .skipChildren
    }

    private func extractFuncName(_ node: FunctionCallExprSyntax) -> String? {
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
            return member.declName.baseName.text
        }
        if let id = node.calledExpression.as(DeclReferenceExprSyntax.self) {
            return id.baseName.text
        }
        return nil
    }

    private func isIntegerLiteral(_ expr: ExprSyntax) -> Bool {
        if expr.is(IntegerLiteralExprSyntax.self) { return true }
        if let prefix = expr.as(PrefixOperatorExprSyntax.self),
           prefix.expression.is(IntegerLiteralExprSyntax.self) { return true }
        return false
    }

    private func lineNumber(of node: some SyntaxProtocol) -> Int {
        node.startLocation(converter: .init(fileName: "", tree: node.root)).line
    }
}

// MARK: - Return statement checker
private final class ReturnChecker: SyntaxVisitor {

    let returnType: String
    var violations: [Violation] = []

    init(viewMode: SyntaxTreeViewMode, returnType: String) {
        self.returnType = returnType
        super.init(viewMode: viewMode)
    }

    override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
        if let expr = node.expression {
            if expr.is(IntegerLiteralExprSyntax.self) {
                violations.append(Violation(
                    line: node.startLocation(converter: .init(fileName: "", tree: node.root)).line,
                    message: "returning integer literal in \(returnType) function — use .0 suffix"
                ))
            }
        }
        return .skipChildren
    }

    // Don't descend into nested functions/closures
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}
