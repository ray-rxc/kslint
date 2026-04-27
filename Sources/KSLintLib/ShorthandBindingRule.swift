import SwiftSyntax

public struct ShorthandBindingRule: LintRule {
    public init() {}
    public func check(tree: SourceFileSyntax,
                      source: String,
                      filePath: String) -> [Violation] {
        let visitor = ShorthandBindingVisitor(viewMode: .sourceAccurate)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class ShorthandBindingVisitor: SyntaxVisitor {

    var violations: [Violation] = []

    override func visit(_ node: OptionalBindingConditionSyntax) -> SyntaxVisitorContinueKind {
        // if let x = x → should be if let x
        guard let initializer = node.initializer,
              let pattern = node.pattern.as(IdentifierPatternSyntax.self),
              let rhs = initializer.value.as(DeclReferenceExprSyntax.self) else {
            return .visitChildren
        }
        if pattern.identifier.text == rhs.baseName.text {
            let line = node.startLocation(converter: .init(fileName: "", tree: node.root)).line
            violations.append(Violation(
                line: line,
                message: "use shorthand: '\(node.bindingSpecifier.text) \(pattern.identifier.text)' instead of '\(node.bindingSpecifier.text) \(pattern.identifier.text) = \(rhs.baseName.text)'"
            ))
        }
        return .visitChildren
    }
}
