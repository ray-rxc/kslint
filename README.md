# kslint

Swift linter with auto-fix, built on [SwiftSyntax](https://github.com/swiftlang/swift-syntax).

## Install

### Homebrew
```bash
brew install ray-rxc/tap/kslint
```

### Manual
Download the latest binary from [Releases](https://github.com/ray-rxc/kslint/releases) and place it in your `$PATH`.

## Usage

```bash
# Lint all Swift files in a directory
kslint KiroStation

# Lint only git-changed files
kslint KiroStation --diff

# Auto-fix (trailing whitespace, import sort, brace style, etc.)
kslint KiroStation --fix

# Run specific rules only
kslint KiroStation --rules guard,wrap-params

# Self-update to latest version
kslint --update
```

## Rules

| Rule | Description | Auto-fix |
|------|-------------|----------|
| `guard` | Guard must be at top of scope, single guard per scope | ✅ (if→guard) |
| `float-literal` | Use `.0` suffix for float parameters | ❌ |
| `class-blank-line` | Blank line after class/struct/enum opening brace | ✅ |
| `wrap-params` | Wrap parameters when 3+ args | ❌ |
| `shorthand-binding` | Use shorthand optional binding (`if let x` → `if let x`) | ❌ |
| `brace-style` | Opening brace on same line | ✅ |
| `ifdef-indent` | Indent `#if`/`#endif` blocks | ✅ |
| `continuation-indent` | Continuation indent alignment | ✅ |
| `mark-blank-line` | Blank line before `// MARK:` | ✅ |

## Update

```bash
kslint --update        # Download and install latest version
kslint --version       # Show current version
```

## Build from source

```bash
swift build -c release
cp .build/release/kslint /usr/local/bin/
```

## License

MIT
