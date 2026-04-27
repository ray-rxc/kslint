import ArgumentParser
import Foundation
import KSLintLib
import SwiftParser
import SwiftSyntax

let kslintVersion = "0.1.0"

@main
struct KSLint: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Swift linter with auto-fix", version: kslintVersion)

    @Argument(help: "Target directory or file")
    var path: String?

    @Option(name: .long, help: "Comma-separated rules to run (default: all)")
    var rules: String?

    @Flag(name: .long, help: "Only lint files changed in git (staged + unstaged)")
    var diff: Bool = false

    @Flag(name: .long, help: "Auto-fix")
    var fix: Bool = false

    @Flag(name: .long, help: "Update to the latest version")
    var update: Bool = false

    func run() throws {
        if update {
            try selfUpdate()
            return
        }

        if path == nil {
            print("Usage: kslint <path> [--fix] [--diff]")
            throw ExitCode.failure
        }
        let target = path!

        let files = diff ? collectDiffFiles(at: target) : collectSwiftFiles(at: target)
        if diff { print("📂 \(files.count) changed file(s)") }

        if fix {
            var fixedCount = 0
            for file in files {
                let original = try String(contentsOfFile: file, encoding: .utf8)
                var text = original
                text = fixTrailingWhitespace(text)
                text = fixClassBlankLine(text)
                text = fixImportSort(text)
                text = fixBraceStyle(text)
                text = fixIfDefIndent(text)
                text = fixContinuationIndent(text)
                text = fixMarkBlankLine(text)
                text = fixGuardToIf(text)
                text = fixWrapParams(text)
                if text != original {
                    try text.write(toFile: file,
                                   atomically: true,
                                   encoding: .utf8)
                    fixedCount += 1
                }
            }
            print("🔧 Fixed \(fixedCount) file(s).")
            return
        }

        let enabledRules: Set<String>? = rules.map { Set($0.split(separator: ",").map(String.init)) }
        let allRules: [(String, any LintRule)] = [
            ("guard", GuardRule()),
            ("float-literal", FloatLiteralRule()),
            ("class-blank-line", ClassBlankLineRule()),
            ("wrap-params", WrapParamsRule()),
            ("shorthand-binding", ShorthandBindingRule()),
            ("brace-style", BraceStyleRule()),
            ("ifdef-indent", IfDefIndentRule()),
            ("continuation-indent", ContinuationIndentRule()),
            ("mark-blank-line", MarkBlankLineRule()),
        ]
        let activeRules = allRules.filter { enabledRules == nil || enabledRules!.contains($0.0) }

        var totalViolations = 0
        var totalNotices = 0
        for file in files {
            let source = try String(contentsOfFile: file, encoding: .utf8)
            let tree = Parser.parse(source: source)
            for (name, rule) in activeRules {
                for v in rule.check(tree: tree,
                                    source: source,
                                    filePath: file) {
                    let prefix = v.severity == .notice ? "💡" : " "
                    print("\(prefix) \(file):\(v.line): [\(name)] \(v.message)")
                    if v.severity == .notice { totalNotices += 1 } else { totalViolations += 1 }
                }
            }
        }

        if totalNotices > 0 { print("\n💡 \(totalNotices) notice(s).") }
        if totalViolations > 0 {
            print("❌ \(totalViolations) violation(s).")
            throw ExitCode.failure
        } else {
            print("✅ No violations.")
        }
    }
}

// MARK: - Self Update
private func selfUpdate() throws {
    let repo = "ray-rxc/kslint"
    let apiURL = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!

    print("Checking for updates...")
    var request = URLRequest(url: apiURL)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    request.timeoutInterval = 10

    let sem = DispatchSemaphore(value: 0)
    var result: (data: Data, response: URLResponse)?
    var fetchError: (any Error)?

    URLSession.shared.dataTask(with: request) { data, response, error in
        if let data, let response { result = (data, response) }
        fetchError = error
        sem.signal()
    }.resume()
    sem.wait()

    if result == nil {
        print("❌ Failed: \(fetchError?.localizedDescription ?? "unknown")")
        throw ExitCode.failure
    }

    let json = try JSONSerialization.jsonObject(with: result!.data) as? [String: Any]
    let tagName = json?["tag_name"] as? String
    if tagName == nil {
        print("❌ No release found")
        throw ExitCode.failure
    }

    let latest = tagName!.hasPrefix("v") ? String(tagName!.dropFirst()) : tagName!
    if latest == kslintVersion {
        print("✅ Already up to date (v\(kslintVersion))")
        return
    }

    print("Updating v\(kslintVersion) → v\(latest)...")

    var sysinfo = utsname()
    uname(&sysinfo)
    let machine = withUnsafePointer(to: &sysinfo.machine) {
        $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
    }
    let arch = machine.contains("arm64") ? "arm64" : "x86_64"
    let assetName = "kslint-\(arch)-apple-macosx"

    let assets = json?["assets"] as? [[String: Any]]
    let asset = assets?.first(where: { ($0["name"] as? String) == assetName })
    let downloadURL = asset?["browser_download_url"] as? String
    if downloadURL == nil {
        print("❌ No binary for \(arch)")
        throw ExitCode.failure
    }

    var dlResult: (data: Data, response: URLResponse)?
    let dlSem = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: URL(string: downloadURL!)!) { data, response, _ in
        if let data, let response { dlResult = (data, response) }
        dlSem.signal()
    }.resume()
    dlSem.wait()

    if dlResult?.data == nil || dlResult!.data.isEmpty {
        print("❌ Download failed")
        throw ExitCode.failure
    }

    let currentPath = ProcessInfo.processInfo.arguments[0]
    let resolvedPath: String
    if currentPath.hasPrefix("/") {
        resolvedPath = currentPath
    } else {
        resolvedPath = (FileManager.default.currentDirectoryPath as NSString)
            .appendingPathComponent(currentPath)
    }

    let tmpPath = resolvedPath + ".new"
    let backupPath = resolvedPath + ".bak"

    try dlResult!.data.write(to: URL(fileURLWithPath: tmpPath))
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmpPath)

    if FileManager.default.fileExists(atPath: backupPath) {
        try FileManager.default.removeItem(atPath: backupPath)
    }
    try FileManager.default.moveItem(atPath: resolvedPath, toPath: backupPath)
    try FileManager.default.moveItem(atPath: tmpPath, toPath: resolvedPath)
    try FileManager.default.removeItem(atPath: backupPath)

    print("✅ Updated to v\(latest)")
}

// MARK: - File Collection
func collectSwiftFiles(at path: String) -> [String] {
    let fm = FileManager.default
    var isDir: ObjCBool = false
    if !fm.fileExists(atPath: path, isDirectory: &isDir) { return [] }
    if !isDir.boolValue { return path.hasSuffix(".swift") ? [path] : [] }
    var files: [String] = []
    if let enumerator = fm.enumerator(atPath: path) {
        while let item = enumerator.nextObject() as? String {
            if item.hasSuffix(".swift") && !item.contains("/Build/") && !item.contains(".build/") {
                files.append((path as NSString).appendingPathComponent(item))
            }
        }
    }
    return files.sorted()
}

func collectDiffFiles(at basePath: String) -> [String] {
    let commands = [
        "git diff --name-only -- '*.swift'",
        "git diff --cached --name-only -- '*.swift'",
        "git ls-files --others --exclude-standard -- '*.swift'",
    ]
    var fileSet = Set<String>()
    let fm = FileManager.default
    for cmd in commands {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", cmd]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        if let output = String(data: data, encoding: .utf8) {
            for line in output.split(separator: "\n") where String(line).hasSuffix(".swift") {
                fileSet.insert(String(line))
            }
        }
    }
    let cwd = fm.currentDirectoryPath
    return fileSet.sorted().compactMap { relative in
        let abs = (cwd as NSString).appendingPathComponent(relative)
        if !fm.fileExists(atPath: abs) { return nil }
        let resolvedBase = (cwd as NSString).appendingPathComponent(basePath)
        if !abs.hasPrefix(resolvedBase) { return nil }
        return abs
    }
}
