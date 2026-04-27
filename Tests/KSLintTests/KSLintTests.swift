import KSLintLib
import SwiftParser
import SwiftSyntax
import Testing

// MARK: - Helper
func lint(_ source: String, rule: any LintRule) -> [Violation] {
    let tree = Parser.parse(source: source)
    return rule.check(tree: tree, source: source, filePath: "test.swift")
}

func errors(_ violations: [Violation]) -> [Violation] {
    violations.filter { $0.severity == .error }
}

func notices(_ violations: [Violation]) -> [Violation] {
    violations.filter { $0.severity == .notice }
}

// MARK: - GuardRule
@Suite struct GuardRuleTests {
    let rule = GuardRule()

    @Test func topGuardIsValid() {
        let src = """
        func foo() {
            guard x > 0 else { return }
            doSomething()
        }
        """
        #expect(errors(lint(src, rule: rule)).isEmpty)
    }

    @Test func guardNotAtTopIsViolation() {
        let src = """
        func foo() {
            let x = 1
            guard x > 0 else { return }
        }
        """
        #expect(errors(lint(src, rule: rule)).count == 1)
    }

    @Test func multipleGuardsIsViolation() {
        let src = """
        func foo() {
            guard x > 0 else { return }
            guard y > 0 else { return }
        }
        """
        #expect(errors(lint(src, rule: rule)).count == 1)
    }

    @Test func ifEarlyReturnAtTopIsViolation() {
        let src = """
        func foo() {
            if x > 0 { return }
            doSomething()
        }
        """
        #expect(errors(lint(src, rule: rule)).count == 1)
    }

    @Test func ifElseEarlyReturnAtTopIsViolation() {
        let src = """
        func foo() {
            if x > 0 {
                doSomething()
            } else {
                return
            }
        }
        """
        #expect(errors(lint(src, rule: rule)).count == 1)
    }

    @Test func ifLetEarlyReturnIsNotice() {
        let src = """
        func foo() {
            if let val = optional { return val }
            return defaultValue
        }
        """
        let v = lint(src, rule: rule)
        #expect(errors(v).isEmpty)
        #expect(notices(v).count == 1)
    }

    @Test func consecutiveIfEarlyReturnIsExcluded() {
        let src = """
        func foo() -> String {
            if a { return "a" }
            if b { return "b" }
            return "c"
        }
        """
        #expect(errors(lint(src, rule: rule)).isEmpty)
    }

    @Test func ifCaseIsExcluded() {
        let src = """
        func foo() {
            if case .some = x { return }
            doSomething()
        }
        """
        #expect(errors(lint(src, rule: rule)).isEmpty)
    }

    @Test func multipleGuardsInWhileIsViolation() {
        let src = """
        func foo() {
            while true {
                guard x else { break }
                guard y else { break }
            }
        }
        """
        let v = errors(lint(src, rule: rule))
        #expect(v.count == 1)
        #expect(v[0].message.contains("combine with comma, or use 'if'"))
    }

    @Test func bothBranchesEarlyExitIsExcluded() {
        let src = """
        func foo() {
            if x { return true } else { return false }
        }
        """
        #expect(errors(lint(src, rule: rule)).isEmpty)
    }
}

// MARK: - ClassBlankLineRule
@Suite struct ClassBlankLineRuleTests {
    let rule = ClassBlankLineRule()

    @Test func classNeedsBlankLine() {
        let src = """
        class Foo {
            var x = 1
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func classWithBlankLineIsValid() {
        let src = """
        class Foo {

            var x = 1
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func structNoBlankLine() {
        let src = """
        struct Foo {
            var x = 1
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func structWithBlankLineIsViolation() {
        let src = """
        struct Foo {

            var x = 1
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func enumNoBlankLine() {
        let src = """
        enum Foo {
            case a
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func enumWithBlankLineIsViolation() {
        let src = """
        enum Foo {

            case a
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }
}

// MARK: - WrapParamsRule
@Suite struct WrapParamsRuleTests {
    let rule = WrapParamsRule()

    @Test func twoArgsOnOneLineIsValid() {
        let src = """
        func foo() {
            bar(a: 1, b: 2)
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func twoArgsOnTwoLinesIsViolation() {
        let src = """
        func foo() {
            bar(a: 1,
                b: 2)
        }
        """
        // 120자 이내이면 위반
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func threeArgsOnOneLineIsViolation() {
        let src = """
        func foo() {
            bar(a: 1, b: 2, c: 3)
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func threeArgsAlignedIsValid() {
        let src = """
        func foo() {
            bar(a: 1,
                b: 2,
                c: 3)
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func threeArgsMisalignedIsViolation() {
        let src = """
        func foo() {
            bar(a: 1,
              b: 2,
              c: 3)
        }
        """
        #expect(lint(src, rule: rule).count == 2) // b and c misaligned
    }
}

// MARK: - BraceStyleRule
@Suite struct BraceStyleRuleTests {
    let rule = BraceStyleRule()

    @Test func krStyleIsValid() {
        let src = """
        func foo() {
            if true {
            }
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func allmanStyleIsViolation() {
        let src = """
        func foo()
        {
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func braceAfterEmptyLineIsIgnored() {
        let src = """
        func foo() {

        {
            // closure
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func braceAfterCommentIsIgnored() {
        let src = """
        // comment
        {
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func braceAfterPreprocessorIsIgnored() {
        let src = """
        #if DEBUG
        {
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }
}

// MARK: - ShorthandBindingRule
@Suite struct ShorthandBindingRuleTests {
    let rule = ShorthandBindingRule()

    @Test func shorthandIsValid() {
        let src = """
        if let x {
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func redundantBindingIsViolation() {
        let src = """
        if let x = x {
        }
        """
        #expect(lint(src, rule: rule).count == 1)
    }
}

// MARK: - IfDefIndentRule
@Suite struct IfDefIndentRuleTests {
    let rule = IfDefIndentRule()

    @Test func noIndentIsValid() {
        let src = """
        #if DEBUG
        let x = 1
        #endif
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func indentedIsViolation() {
        let src = """
        #if DEBUG
            let x = 1
        #endif
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func elseBlockIsChecked() {
        let src = """
        #if DEBUG
        let x = 1
        #else
            let x = 2
        #endif
        """
        #expect(lint(src, rule: rule).count == 1)
    }
}

// MARK: - ContinuationIndentRule
@Suite struct ContinuationIndentRuleTests {
    let rule = ContinuationIndentRule()

    @Test func valueOnSameLineIsValid() {
        let src = """
        let x = 1
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func valueOnNextLineIsViolation() {
        let src = """
        let x =
            1
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func multilineExpressionOnSameLineIsValid() {
        let src = """
        let x = foo()
            ?? bar()
        """
        #expect(lint(src, rule: rule).isEmpty)
    }
}

// MARK: - MarkBlankLineRule
@Suite struct MarkBlankLineRuleTests {
    let rule = MarkBlankLineRule()

    @Test func blankBeforeMarkIsValid() {
        let src = """
        var x = 1

        // MARK: - Section
        func foo() {}
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func noBlankBeforeMarkIsViolation() {
        let src = """
        var x = 1
        // MARK: - Section
        func foo() {}
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func blankAfterMarkIsViolation() {
        let src = """
        var x = 1

        // MARK: - Section

        func foo() {}
        """
        #expect(lint(src, rule: rule).count == 1)
    }

    @Test func markAfterOpenBraceNoBlankNeeded() {
        let src = """
        class Foo {
        // MARK: - Section
        func foo() {}
        }
        """
        #expect(lint(src, rule: rule).isEmpty)
    }

    @Test func consecutiveMarksAllowBlankBetween() {
        let src = """
        var x = 1

        // MARK: - A

        // MARK: - B
        func foo() {}
        """
        #expect(lint(src, rule: rule).isEmpty)
    }
}

// MARK: - Fix functions
@Suite struct FixerTests {
    @Test func fixTrailingWhitespaceRemovesSpaces() {
        #expect(fixTrailingWhitespace("let x = 1   \nlet y = 2\t ") == "let x = 1\nlet y = 2")
    }

    @Test func fixImportSortSortsAlphabetically() {
        let input = "import Foundation\nimport AppKit\n\nclass Foo {}"
        let expected = "import AppKit\nimport Foundation\n\nclass Foo {}"
        #expect(fixImportSort(input) == expected)
    }

    @Test func fixBraceStyleJoinsLines() {
        let input = "func foo()\n{\n}"
        #expect(fixBraceStyle(input) == "func foo() {\n}")
    }

    @Test func fixIfDefIndentRemovesExtraIndent() {
        let input = "#if DEBUG\n    let x = 1\n#endif"
        #expect(fixIfDefIndent(input) == "#if DEBUG\nlet x = 1\n#endif")
    }

    @Test func fixContinuationIndentJoinsLines() {
        let input = "    let x =\n        1 + 2"
        #expect(fixContinuationIndent(input) == "    let x = 1 + 2")
    }

    @Test func fixMarkBlankLineInsertsAboveRemovesBelow() {
        let input = "var x = 1\n// MARK: - A\n\nfunc foo() {}"
        let expected = "var x = 1\n\n// MARK: - A\nfunc foo() {}"
        #expect(fixMarkBlankLine(input) == expected)
    }

    @Test func fixClassBlankLineInsertsForClass() {
        let input = "class Foo {\n    var x = 1\n}"
        let result = fixClassBlankLine(input)
        #expect(result.contains("class Foo {\n\n"))
    }

    @Test func fixClassBlankLineRemovesForEnum() {
        let input = "enum Foo {\n\n    case a\n}"
        let result = fixClassBlankLine(input)
        #expect(!result.contains("enum Foo {\n\n"))
    }
}

// MARK: - Guard-to-If & WrapParams Fixer Tests

@Suite struct WrapParamsFixerTests {
    @Test func threeParamsWrapped() {
        let input = "func foo(a: Int, b: String, c: Bool) -> String {\n    return \"\"\n}\n"
        let result = fixWrapParams(input)
        #expect(result.contains("foo(a: Int,\n"))
        #expect(result.contains("c: Bool)"))
    }

    @Test func threeArgsWrapped() {
        let input = "let x = bar(one: 1, two: 2, three: 3)\n"
        let result = fixWrapParams(input)
        #expect(result.contains("bar(one: 1,\n"))
        #expect(result.contains("three: 3)"))
    }

    @Test func twoParamsJoined() {
        let input = "func two(a: Int,\n         b: String) {\n}\n"
        let result = fixWrapParams(input)
        #expect(result.contains("two(a: Int, b: String)"))
    }

    @Test func stringLiteralSafe() {
        let input = "guard let r = text.range(of: \" else { \") else { return }\n"
        let result = fixWrapParams(input)
        #expect(result == input)
    }

    @Test func twoOnOneLineNoChange() {
        let input = "func foo(a: Int, b: String) {\n}\n"
        let result = fixWrapParams(input)
        #expect(result == input)
    }

    @Test func producesValidSyntax() {
        let input = """
        class Foo {
            func bar(x: Int, y: String, z: Bool) {
                let result = baz(a: 1, b: "hello", c: true)
                print(result)
            }
        }
        """
        let result = fixWrapParams(input)
        let tree = Parser.parse(source: result)
        #expect(!tree.hasError)
    }
}
