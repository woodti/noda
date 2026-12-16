import AppKit
import Foundation

/// Cross-process notifications between `noda` CLI and the running `Noda.app`.
public enum NodaNotification {
    public static let boardDidChange = Notification.Name("app.noda.mac.boardDidChange")
    public static let openBoard = Notification.Name("app.noda.mac.openBoard")
}

/// Structured output returned by `NodaCLIEngine.run(...)`, making every CLI command
/// deterministic and unit-testable in SwiftPM without spawning child processes.
public struct NodaCLIResult: Sendable, Equatable {
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32 = 0, stdout: String = "", stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Pure Swift CLI engine on top of `NodaCore` so Claude Code, Codex, Cursor, OpenCode,
/// and terminal users can create, read, patch, export, and open `.noda` boards natively.
public enum NodaCLIEngine {
    public static let fallbackVersion = "0.2.1"

    public static var currentVersion: String {
        if let execPath = CommandLine.arguments.first {
            let execURL = URL(fileURLWithPath: execPath).resolvingSymlinksInPath()
            let plistURL = execURL
                .deletingLastPathComponent() // MacOS
                .deletingLastPathComponent() // Contents
                .appendingPathComponent("Info.plist")
            if let data = try? Data(contentsOf: plistURL),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let v = plist["CFBundleShortVersionString"] as? String,
               !v.isEmpty {
                return v
            }
        }
        return fallbackVersion
    }

    public static func run(
        arguments: [String],
        stdin: String? = nil,
        workspace: WorkspaceManager = WorkspaceManager(),
        notifyRunningApp: Bool = true,
        openHandler: ((URL) -> Int32)? = nil
    ) -> NodaCLIResult {
        guard let first = arguments.first else {
            return NodaCLIResult(exitCode: 0, stdout: mainHelpText)
        }

        switch first {
        case "-h", "--help", "help":
            return NodaCLIResult(exitCode: 0, stdout: mainHelpText)
        case "-v", "--version", "version":
            return NodaCLIResult(exitCode: 0, stdout: "noda \(currentVersion)\n")
        case "list", "ls":
            return handleList(Array(arguments.dropFirst()), workspace: workspace)
        case "read", "show", "inspect":
            return handleRead(Array(arguments.dropFirst()), workspace: workspace)
        case "create", "new":
            return handleCreate(
                Array(arguments.dropFirst()),
                stdin: stdin,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp,
                openHandler: openHandler
            )
        case "mermaid":
            return handleMermaid(
                Array(arguments.dropFirst()),
                stdin: stdin,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp,
                openHandler: openHandler
            )
        case "mindmap":
            return handleMindMap(
                Array(arguments.dropFirst()),
                stdin: stdin,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp,
                openHandler: openHandler
            )
        case "table":
            return handleTable(
                Array(arguments.dropFirst()),
                stdin: stdin,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp,
                openHandler: openHandler
            )
        case "patch", "edit":
            return handlePatch(
                Array(arguments.dropFirst()),
                stdin: stdin,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp,
                openHandler: openHandler
            )
        case "page", "pages":
            return handlePage(
                Array(arguments.dropFirst()),
                workspace: workspace,
                notifyRunningApp: notifyRunningApp
            )
        case "export":
            return handleExport(Array(arguments.dropFirst()), workspace: workspace)
        case "open":
            return handleOpen(Array(arguments.dropFirst()), workspace: workspace, openHandler: openHandler)
        case "schema":
            return NodaCLIResult(exitCode: 0, stdout: patchSchemaJSON + "\n")
        default:
            return NodaCLIResult(
                exitCode: 2,
                stderr: "Unknown command: '\(first)'. Run 'noda --help' to see available commands.\n"
            )
        }
    }

    // MARK: - Argument Parsing Helpers

    private struct ParsedArgs {
        var positionals: [String] = []
        var options: [String: String] = [:]
        var flags: Set<String> = []

        func hasFlag(_ names: String...) -> Bool {
            names.contains { flags.contains($0) }
        }

        func option(_ names: String...) -> String? {
            for name in names {
                if let val = options[name] { return val }
            }
            return nil
        }
    }

    private static let booleanFlags: Set<String> = [
        "--json", "--open", "--new-window", "--replace", "--dark", "--list", "-h", "--help"
    ]

    private static func parseArgs(_ args: [String]) -> ParsedArgs {
        var parsed = ParsedArgs()
        var i = 0
        var literalMode = false
        while i < args.count {
            let arg = args[i]
            if literalMode {
                parsed.positionals.append(arg)
                i += 1
                continue
            }
            if arg == "--" {
                literalMode = true
                i += 1
                continue
            }
            if arg.hasPrefix("--"), let eqIdx = arg.firstIndex(of: "=") {
                let key = String(arg[..<eqIdx])
                let val = String(arg[arg.index(after: eqIdx)...])
                parsed.options[key] = val
                i += 1
                continue
            }
            if booleanFlags.contains(arg) {
                parsed.flags.insert(arg)
                i += 1
                continue
            }
            if arg.hasPrefix("--") || (arg.hasPrefix("-") && arg.count == 2) {
                if i + 1 < args.count {
                    parsed.options[arg] = args[i + 1]
                    i += 2
                } else {
                    parsed.flags.insert(arg)
                    i += 1
                }
                continue
            }
            parsed.positionals.append(arg)
            i += 1
        }
        return parsed
    }

    /// Resolves inline text, `@path/to/file`, `-` (stdin), or fallback stdin.
    private static func resolveInputPayload(
        inline: String?,
        filePath: String?,
        stdin: String?
    ) throws -> String? {
        if let filePath, !filePath.isEmpty {
            let url = URL(fileURLWithPath: (filePath as NSString).expandingTildeInPath)
            return try String(contentsOf: url, encoding: .utf8)
        }
        if let inline {
            if inline == "-" {
                return stdin
            }
            if inline.hasPrefix("@"), inline.count > 1 {
                let path = (String(inline.dropFirst()) as NSString).expandingTildeInPath
                return try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
            }
            return inline
        }
        if let stdin, !stdin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return stdin
        }
        return nil
    }

    // MARK: - Board & Page Resolution

    private enum ResolveError: LocalizedError {
        case notFound(String)
        case ambiguous(String, [BoardSummary])
        case invalidPage(String)

        var errorDescription: String? {
            switch self {
            case .notFound(let query):
                return "Board not found: '\(query)'. Run 'noda list' to see available boards, or pass a .noda file path."
            case .ambiguous(let query, let matches):
                let names = matches.prefix(6).map { "  - \($0.title) (\($0.url.path))" }.joined(separator: "\n")
                return "Ambiguous board '\(query)'. Matches:\n\(names)\nPass a more specific title or full file path."
            case .invalidPage(let selector):
                return "Page not found: '\(selector)'."
            }
        }
    }

    private static func resolveBoardURL(_ selector: String, workspace: WorkspaceManager) throws -> URL {
        let expanded = (selector as NSString).expandingTildeInPath
        let directURL = URL(fileURLWithPath: expanded)
        if FileManager.default.fileExists(atPath: directURL.path) {
            return directURL
        }
        if selector.contains("/") || selector.lowercased().hasSuffix(".\(BoardDocument.fileExtension)") || selector.lowercased().hasSuffix(".excalidraw") {
            let cwdURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(selector)
            if FileManager.default.fileExists(atPath: cwdURL.path) {
                return cwdURL
            }
        }

        let boards = workspace.listBoards()
        let q = selector.trimmingCharacters(in: .whitespacesAndNewlines)
        let qLower = q.lowercased()

        // 1. Exact title match
        let exactTitle = boards.filter { $0.title.lowercased() == qLower }
        if exactTitle.count == 1 { return exactTitle[0].url }
        if exactTitle.count > 1 { throw ResolveError.ambiguous(selector, exactTitle) }

        // 2. Exact filename or stem match
        let exactFile = boards.filter {
            $0.url.lastPathComponent.lowercased() == qLower ||
            $0.url.deletingPathExtension().lastPathComponent.lowercased() == qLower
        }
        if exactFile.count == 1 { return exactFile[0].url }
        if exactFile.count > 1 { throw ResolveError.ambiguous(selector, exactFile) }

        // 3. Unique substring match on title or relative path
        let partial = boards.filter {
            $0.title.lowercased().contains(qLower) ||
            $0.url.lastPathComponent.lowercased().contains(qLower) ||
            (!$0.folderPath.isEmpty && "\($0.folderPath)/\($0.title)".lowercased().contains(qLower))
        }
        if partial.count == 1 { return partial[0].url }
        if partial.count > 1 { throw ResolveError.ambiguous(selector, partial) }

        throw ResolveError.notFound(selector)
    }

    private static func selectPage(_ selector: String?, in document: inout BoardDocument) throws {
        guard let selector, !selector.isEmpty else { return }
        if let idx = Int(selector), idx >= 1, idx <= document.pages.count {
            document.activePageID = document.pages[idx - 1].id
            return
        }
        let lower = selector.lowercased()
        if let page = document.pages.first(where: { $0.name.lowercased() == lower }) {
            document.activePageID = page.id
            return
        }
        if let page = document.pages.first(where: { $0.name.lowercased().contains(lower) }) {
            document.activePageID = page.id
            return
        }
        throw ResolveError.invalidPage(selector)
    }

    private static func ensurePageForWrite(
        pageSelector: String?,
        newPageName: String?,
        in document: inout BoardDocument
    ) throws {
        if let newPageName, !newPageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let trimmed = newPageName.trimmingCharacters(in: .whitespacesAndNewlines)
            let page = BoardPage(name: trimmed, viewport: ViewportState(offset: Point2D(x: 90, y: 40), zoom: 1.0))
            document.pages.append(page)
            document.activePageID = page.id
            return
        }
        try selectPage(pageSelector, in: &document)
    }

    private static func nextOrigin(in document: BoardDocument, replace: Bool) -> Point2D {
        if replace || document.elements.isEmpty {
            return Point2D(x: 120, y: 120)
        }
        if let bounds = document.contentBounds {
            return Point2D(x: bounds.minX, y: bounds.maxY + 90)
        }
        return Point2D(x: 120, y: 120)
    }

    private static func applyStyleOverrides(
        style: String?,
        theme: String?,
        background: String?,
        to document: inout BoardDocument
    ) throws {
        if let style, !style.isEmpty {
            guard let parsed = RenderStyle(rawValue: style) else {
                throw NSError(
                    domain: "NodaCLI",
                    code: 10,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid --style '\(style)'. Expected: sketchy | architectural"]
                )
            }
            document.renderStyle = parsed
            for idx in document.elements.indices {
                document.elements[idx].roughness = parsed == .architectural ? 0.0 : 1.0
            }
        }
        if let theme, !theme.isEmpty {
            guard let parsed = CanvasThemePreset(rawValue: theme) else {
                let valid = CanvasThemePreset.allCases.map(\.rawValue).joined(separator: " | ")
                throw NSError(
                    domain: "NodaCLI",
                    code: 11,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid --theme '\(theme)'. Expected: \(valid)"]
                )
            }
            document.themePreset = parsed
        }
        if let background, !background.isEmpty {
            guard let parsed = CanvasBackground(rawValue: background) else {
                let valid = CanvasBackground.allCases.map(\.rawValue).joined(separator: " | ")
                throw NSError(
                    domain: "NodaCLI",
                    code: 12,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid --bg '\(background)'. Expected: \(valid)"]
                )
            }
            document.background = parsed
        }
    }

    private static func saveAndNotify(
        document: inout BoardDocument,
        to url: URL?,
        inFolder folderPath: String = "",
        workspace: WorkspaceManager,
        notifyRunningApp: Bool
    ) throws -> URL {
        document.updatedAt = Date()
        let savedURL = try workspace.save(document, to: url, inFolder: folderPath)
        if notifyRunningApp {
            DistributedNotificationCenter.default().postNotificationName(
                NodaNotification.boardDidChange,
                object: savedURL.standardizedFileURL.path,
                userInfo: nil,
                deliverImmediately: true
            )
        }
        return savedURL
    }

    private static func openInApp(
        url: URL,
        newWindow: Bool = false,
        openHandler: ((URL) -> Int32)?
    ) -> Int32 {
        if let openHandler {
            return openHandler(url)
        }
        let stdURL = url.standardizedFileURL

        // If Noda.app is already running, focus/reuse its existing window via IPC instead of
        // spawning duplicate SwiftUI WindowGroup instances via `/usr/bin/open -a Noda <file>`.
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: "app.noda.mac")
        if let app = runningApps.first(where: { !$0.isTerminated }) {
            DistributedNotificationCenter.default().postNotificationName(
                NodaNotification.openBoard,
                object: stdURL.path,
                userInfo: ["newWindow": newWindow],
                deliverImmediately: true
            )
            app.activate()
            return 0
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        // Prefer Noda.app explicitly so .noda always opens in Noda even before LaunchServices finishes indexing
        process.arguments = ["-a", "Noda", stdURL.path]
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return 0
            }
        } catch {}

        // Fallback to default LaunchServices handler
        let fallback = Process()
        fallback.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        fallback.arguments = [stdURL.path]
        do {
            try fallback.run()
            fallback.waitUntilExit()
            return fallback.terminationStatus
        } catch {
            return 1
        }
    }

    private static func encodeJSONString<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(value),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    // MARK: - Subcommands

    private struct ListBoardItem: Encodable {
        var title: String
        var path: String
        var folder: String
        var pages: Int
        var elements: Int
        var renderStyle: String
        var themePreset: String
        var pinned: Bool
        var updatedAt: Date
    }

    private static func handleList(_ args: [String], workspace: WorkspaceManager) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") {
            return NodaCLIResult(stdout: "Usage: noda list [--folder <path>] [--json]\n")
        }
        let folderFilter = parsed.option("--folder", "-f")
        var boards = workspace.listBoards()
        if let folderFilter {
            let norm = folderFilter.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            boards = boards.filter { $0.folderPath == norm || $0.folderPath.hasPrefix(norm + "/") }
        }

        if parsed.hasFlag("--json") {
            let items = boards.map {
                ListBoardItem(
                    title: $0.title,
                    path: $0.url.path,
                    folder: $0.folderPath,
                    pages: $0.pageCount,
                    elements: $0.elementCount,
                    renderStyle: $0.renderStyle.rawValue,
                    themePreset: $0.themePreset.rawValue,
                    pinned: $0.isPinned,
                    updatedAt: $0.updatedAt
                )
            }
            return NodaCLIResult(stdout: encodeJSONString(items) + "\n")
        }

        if boards.isEmpty {
            return NodaCLIResult(stdout: "No boards found in \(workspace.rootURL.path)\n")
        }

        var lines: [String] = []
        for b in boards {
            let folderPrefix = b.folderPath.isEmpty ? "" : "[\(b.folderPath)] "
            let pin = b.isPinned ? "* " : ""
            lines.append("\(pin)\(folderPrefix)\(b.title)  (\(b.elementCount) elements, \(b.pageCount)p, \(b.renderStyle.rawValue)/\(b.themePreset.rawValue))")
            lines.append("    \(b.url.path)")
        }
        return NodaCLIResult(stdout: lines.joined(separator: "\n") + "\n")
    }

    private static func handleRead(_ args: [String], workspace: WorkspaceManager) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda read <board> [--page <name|index>] [--format json|mermaid|summary]\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try selectPage(parsed.option("--page", "-p"), in: &doc)
            let format = (parsed.option("--format", "-f") ?? "json").lowercased()

            switch format {
            case "json":
                let snap = CanvasAIProtocol.buildSnapshot(for: doc).snapshot
                return NodaCLIResult(stdout: snap.toPrettyJSON() + "\n")
            case "mermaid", "mmd":
                let code = MermaidEngine.export(document: doc)
                return NodaCLIResult(stdout: code + "\n")
            case "summary", "text":
                let snap = CanvasAIProtocol.buildSnapshot(for: doc).snapshot
                var lines: [String] = []
                lines.append("Board: \(doc.title)")
                lines.append("Path:  \(url.path)")
                lines.append("Style: \(doc.renderStyle.rawValue) | Theme: \(doc.themePreset.rawValue) | Background: \(doc.background.rawValue)")
                let pageList = doc.pages.enumerated().map { i, p in
                    let marker = p.id == doc.activePageID ? "*" : ""
                    return "\(marker)\(i + 1):\(p.name)(\(p.elements.count))"
                }.joined(separator: ", ")
                lines.append("Pages: \(pageList)")
                lines.append("Nodes (\(snap.nodes.count)):")
                for n in snap.nodes {
                    let label = n.text.replacingOccurrences(of: "\n", with: " ")
                    let roleSuffix = n.role.map { " @\($0)" } ?? ""
                    lines.append("  \(n.ref) [\(n.kind)\(roleSuffix)] \"\(label)\" (\(n.x),\(n.y) \(n.w)x\(n.h))")
                }
                if !snap.edges.isEmpty {
                    lines.append("Edges (\(snap.edges.count)):")
                    for e in snap.edges {
                        let lbl = e.label.map { " \"\($0)\"" } ?? ""
                        lines.append("  \(e.ref) \(e.from) -> \(e.to)\(lbl)")
                    }
                }
                return NodaCLIResult(stdout: lines.joined(separator: "\n") + "\n")
            default:
                return NodaCLIResult(exitCode: 2, stderr: "Unknown --format '\(format)'. Expected: json | mermaid | summary\n")
            }
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private struct MutateSummary: Encodable {
        var title: String
        var path: String
        var page: String
        var elementCount: Int
        var renderStyle: String
        var themePreset: String
        var appliedCount: Int?
        var warnings: [String]?
    }

    private static func handleCreate(
        _ args: [String],
        stdin: String?,
        workspace: WorkspaceManager,
        notifyRunningApp: Bool,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: """
                Usage: noda create <title> [options]
                  --folder <path>             Folder inside workspace (created if needed)
                  --out <file.noda>           Write to an explicit path instead of workspace
                  --style <sketchy|architectural>
                  --theme <paper|pureWhite|sage|mist|blueprint|midnight|adaptive>
                  --bg <dots|grid|isometric|lined|plain>
                  --mermaid <code|-|@file>    Seed with a Mermaid flowchart or mindmap
                  --mindmap <outline|-|@file> Seed with a Markdown mind map outline
                  --layout <balanced|rightTree|downTree>
                  --table <markdown|-|@file>  Seed with a Markdown table
                  --patch <json|-|@file>      Apply a CanvasPatchBatch JSON payload
                  --open                      Focus or open immediately in Noda.app (reuses existing window)
                  --new-window                Open in a new separate window instead of reusing
                  --json                      Emit machine-readable JSON result
                """
            )
        }

        do {
            let title = parsed.positionals[0]
            var doc = BoardDocument(title: title)
            try applyStyleOverrides(
                style: parsed.option("--style", "-s"),
                theme: parsed.option("--theme", "-t"),
                background: parsed.option("--bg", "--background"),
                to: &doc
            )

            var warnings: [String] = []
            var appliedCount: Int? = nil

            if let rawMermaid = parsed.option("--mermaid") {
                if let code = try resolveInputPayload(inline: rawMermaid, filePath: nil, stdin: stdin) {
                    let els = MermaidEngine.generateElements(
                        from: code,
                        origin: nextOrigin(in: doc, replace: false),
                        baseZIndex: (doc.elements.map(\.zIndex).max() ?? 0) + 1,
                        renderStyle: doc.renderStyle
                    )
                    if els.isEmpty {
                        warnings.append("Mermaid input produced 0 elements.")
                    } else {
                        doc.elements.append(contentsOf: els)
                    }
                }
            }

            if let rawMindMap = parsed.option("--mindmap") {
                if let outline = try resolveInputPayload(inline: rawMindMap, filePath: nil, stdin: stdin) {
                    let layout = parsed.option("--layout").flatMap { MindMapLayoutStyle(rawValue: $0) } ?? .balanced
                    let els = MindMapLayoutEngine.fromOutline(
                        outline,
                        origin: nextOrigin(in: doc, replace: false),
                        layoutStyle: layout,
                        renderStyle: doc.renderStyle,
                        baseZIndex: (doc.elements.map(\.zIndex).max() ?? 0) + 1
                    )
                    if els.isEmpty {
                        warnings.append("Mind map outline produced 0 nodes.")
                    } else {
                        doc.elements.append(contentsOf: els)
                    }
                }
            }

            if let rawTable = parsed.option("--table") {
                if let md = try resolveInputPayload(inline: rawTable, filePath: nil, stdin: stdin) {
                    guard let tableData = TableData.fromMarkdown(md) else {
                        return NodaCLIResult(exitCode: 1, stderr: "Error: Invalid Markdown pipe table.\n")
                    }
                    let el = makeTableElement(data: tableData, in: doc, replace: false)
                    doc.elements.append(el)
                }
            }

            if let rawPatch = parsed.option("--patch") {
                if let json = try resolveInputPayload(inline: rawPatch, filePath: nil, stdin: stdin) {
                    let snap = CanvasAIProtocol.buildSnapshot(for: doc)
                    let batch = try CanvasAIProtocol.decodePatchBatch(from: json)
                    let report = CanvasAIProtocol.apply(batch: batch, to: &doc, initialRefMap: snap.refToUUID)
                    appliedCount = report.appliedCount
                    warnings.append(contentsOf: report.warnings)
                }
            }

            let explicitOut = parsed.option("--out", "-o").map {
                URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath)
            }
            let folder = parsed.option("--folder", "-f") ?? ""
            let savedURL = try saveAndNotify(
                document: &doc,
                to: explicitOut,
                inFolder: folder,
                workspace: workspace,
                notifyRunningApp: notifyRunningApp
            )

            if parsed.hasFlag("--open") || parsed.hasFlag("--new-window") {
                _ = openInApp(url: savedURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            }

            if parsed.hasFlag("--json") {
                let res = MutateSummary(
                    title: doc.title,
                    path: savedURL.path,
                    page: doc.pages[doc.activePageIndex].name,
                    elementCount: doc.elements.count,
                    renderStyle: doc.renderStyle.rawValue,
                    themePreset: doc.themePreset.rawValue,
                    appliedCount: appliedCount,
                    warnings: warnings.isEmpty ? nil : warnings
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }

            var out = "Created '\(doc.title)' (\(doc.elements.count) elements)\n\(savedURL.path)\n"
            if !warnings.isEmpty {
                out += "Warnings:\n" + warnings.map { "  - \($0)" }.joined(separator: "\n") + "\n"
            }
            return NodaCLIResult(stdout: out)
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private static func handleMermaid(
        _ args: [String],
        stdin: String?,
        workspace: WorkspaceManager,
        notifyRunningApp: Bool,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda mermaid <board> [--code <mermaid> | --file <path> | stdin] [--page <name|index>] [--new-page <name>] [--replace] [--style ...] [--theme ...] [--open] [--json]\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try ensurePageForWrite(
                pageSelector: parsed.option("--page", "-p"),
                newPageName: parsed.option("--new-page"),
                in: &doc
            )
            try applyStyleOverrides(
                style: parsed.option("--style", "-s"),
                theme: parsed.option("--theme", "-t"),
                background: parsed.option("--bg", "--background"),
                to: &doc
            )

            let inline = parsed.option("--code", "-c") ?? (parsed.positionals.count >= 2 ? parsed.positionals[1] : nil)
            guard let code = try resolveInputPayload(inline: inline, filePath: parsed.option("--file", "-f"), stdin: stdin),
                  !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return NodaCLIResult(exitCode: 2, stderr: "Error: Provide Mermaid code via --code, --file, or stdin.\n")
            }

            let replace = parsed.hasFlag("--replace")
            let origin = nextOrigin(in: doc, replace: replace)
            let baseZ = replace ? 1 : (doc.elements.map(\.zIndex).max() ?? 0) + 1
            let generated = MermaidEngine.generateElements(
                from: code,
                origin: origin,
                baseZIndex: baseZ,
                renderStyle: doc.renderStyle
            )
            guard !generated.isEmpty else {
                return NodaCLIResult(exitCode: 1, stderr: "Error: Could not parse any nodes from Mermaid input.\n")
            }
            if replace {
                doc.elements = generated
            } else {
                doc.elements.append(contentsOf: generated)
            }

            let savedURL = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)
            if parsed.hasFlag("--open") || parsed.hasFlag("--new-window") {
                _ = openInApp(url: savedURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            }

            if parsed.hasFlag("--json") {
                let res = MutateSummary(
                    title: doc.title,
                    path: savedURL.path,
                    page: doc.pages[doc.activePageIndex].name,
                    elementCount: doc.elements.count,
                    renderStyle: doc.renderStyle.rawValue,
                    themePreset: doc.themePreset.rawValue,
                    appliedCount: generated.count,
                    warnings: nil
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }
            return NodaCLIResult(stdout: "Updated '\(doc.title)' [\(doc.pages[doc.activePageIndex].name)] with \(generated.count) Mermaid elements (total: \(doc.elements.count))\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private static func handleMindMap(
        _ args: [String],
        stdin: String?,
        workspace: WorkspaceManager,
        notifyRunningApp: Bool,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda mindmap <board> [--outline <md> | --file <path> | stdin] [--layout balanced|rightTree|downTree] [--page <name|index>] [--new-page <name>] [--replace] [--open] [--json]\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try ensurePageForWrite(
                pageSelector: parsed.option("--page", "-p"),
                newPageName: parsed.option("--new-page"),
                in: &doc
            )

            let inline = parsed.option("--outline") ?? (parsed.positionals.count >= 2 ? parsed.positionals[1] : nil)
            guard let outline = try resolveInputPayload(inline: inline, filePath: parsed.option("--file", "-f"), stdin: stdin),
                  !outline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return NodaCLIResult(exitCode: 2, stderr: "Error: Provide a Markdown outline via --outline, --file, or stdin.\n")
            }

            let layout = parsed.option("--layout").flatMap { MindMapLayoutStyle(rawValue: $0) } ?? .balanced
            let replace = parsed.hasFlag("--replace")
            let origin = nextOrigin(in: doc, replace: replace)
            let baseZ = replace ? 1 : (doc.elements.map(\.zIndex).max() ?? 0) + 1
            let nodes = MindMapLayoutEngine.fromOutline(
                outline,
                origin: Point2D(x: origin.x + 260, y: origin.y + 180),
                layoutStyle: layout,
                renderStyle: doc.renderStyle,
                baseZIndex: baseZ
            )
            guard !nodes.isEmpty else {
                return NodaCLIResult(exitCode: 1, stderr: "Error: Could not parse mind map nodes from outline.\n")
            }
            if replace {
                doc.elements = nodes
            } else {
                doc.elements.append(contentsOf: nodes)
            }

            let savedURL = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)
            if parsed.hasFlag("--open") || parsed.hasFlag("--new-window") {
                _ = openInApp(url: savedURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            }

            if parsed.hasFlag("--json") {
                let res = MutateSummary(
                    title: doc.title,
                    path: savedURL.path,
                    page: doc.pages[doc.activePageIndex].name,
                    elementCount: doc.elements.count,
                    renderStyle: doc.renderStyle.rawValue,
                    themePreset: doc.themePreset.rawValue,
                    appliedCount: nodes.count,
                    warnings: nil
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }
            return NodaCLIResult(stdout: "Added \(nodes.count) mind map nodes to '\(doc.title)' [\(doc.pages[doc.activePageIndex].name)]\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private static func makeTableElement(data: TableData, in doc: BoardDocument, replace: Bool) -> CanvasElement {
        let origin = nextOrigin(in: doc, replace: replace)
        let w = max(340.0, min(760.0, Double(data.colCount) * 136.0))
        let h = max(140.0, min(540.0, Double(data.rowCount) * 44.0))
        let baseZ = replace ? 1 : (doc.elements.map(\.zIndex).max() ?? 0) + 1
        return CanvasElement(
            kind: .table,
            frame: Rect2D(x: origin.x, y: origin.y, width: w, height: h),
            fontSize: 13.5,
            strokeColor: .ink,
            fillColor: .fillWhite,
            fillStyle: .solid,
            strokeWidth: 1.8,
            roughness: doc.renderStyle == .architectural ? 0 : 0.75,
            cornerRadius: 10,
            zIndex: baseZ,
            tags: ["table"],
            semanticRole: .dataTable,
            tableData: data
        )
    }

    private static func handleTable(
        _ args: [String],
        stdin: String?,
        workspace: WorkspaceManager,
        notifyRunningApp: Bool,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda table <board> [--markdown <md> | --file <path> | stdin] [--page <name|index>] [--new-page <name>] [--replace] [--open] [--json]\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try ensurePageForWrite(
                pageSelector: parsed.option("--page", "-p"),
                newPageName: parsed.option("--new-page"),
                in: &doc
            )

            let inline = parsed.option("--markdown", "-m") ?? (parsed.positionals.count >= 2 ? parsed.positionals[1] : nil)
            guard let md = try resolveInputPayload(inline: inline, filePath: parsed.option("--file", "-f"), stdin: stdin),
                  let tableData = TableData.fromMarkdown(md) else {
                return NodaCLIResult(exitCode: 1, stderr: "Error: Provide a valid Markdown pipe table via --markdown, --file, or stdin.\n")
            }

            let replace = parsed.hasFlag("--replace")
            let tableEl = makeTableElement(data: tableData, in: doc, replace: replace)
            if replace {
                doc.elements = [tableEl]
            } else {
                doc.elements.append(tableEl)
            }

            let savedURL = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)
            if parsed.hasFlag("--open") || parsed.hasFlag("--new-window") {
                _ = openInApp(url: savedURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            }

            if parsed.hasFlag("--json") {
                let res = MutateSummary(
                    title: doc.title,
                    path: savedURL.path,
                    page: doc.pages[doc.activePageIndex].name,
                    elementCount: doc.elements.count,
                    renderStyle: doc.renderStyle.rawValue,
                    themePreset: doc.themePreset.rawValue,
                    appliedCount: 1,
                    warnings: nil
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }
            return NodaCLIResult(stdout: "Added \(tableData.rowCount)x\(tableData.colCount) table to '\(doc.title)' [\(doc.pages[doc.activePageIndex].name)]\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private static func handlePatch(
        _ args: [String],
        stdin: String?,
        workspace: WorkspaceManager,
        notifyRunningApp: Bool,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda patch <board> [--ops <json> | --file <path> | stdin] [--page <name|index>] [--open] [--json]\nRun 'noda schema' for the CanvasPatchBatch JSON format.\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try selectPage(parsed.option("--page", "-p"), in: &doc)

            let inline = parsed.option("--ops") ?? (parsed.positionals.count >= 2 ? parsed.positionals[1] : nil)
            guard let json = try resolveInputPayload(inline: inline, filePath: parsed.option("--file", "-f"), stdin: stdin),
                  !json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return NodaCLIResult(exitCode: 2, stderr: "Error: Provide CanvasPatchBatch JSON via --ops, --file, or stdin.\n")
            }

            let snap = CanvasAIProtocol.buildSnapshot(for: doc)
            let batch = try CanvasAIProtocol.decodePatchBatch(from: json)
            let report = CanvasAIProtocol.apply(batch: batch, to: &doc, initialRefMap: snap.refToUUID)
            let savedURL = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)

            if parsed.hasFlag("--open") || parsed.hasFlag("--new-window") {
                _ = openInApp(url: savedURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            }

            if parsed.hasFlag("--json") {
                let res = MutateSummary(
                    title: doc.title,
                    path: savedURL.path,
                    page: doc.pages[doc.activePageIndex].name,
                    elementCount: doc.elements.count,
                    renderStyle: doc.renderStyle.rawValue,
                    themePreset: doc.themePreset.rawValue,
                    appliedCount: report.appliedCount,
                    warnings: report.warnings.isEmpty ? nil : report.warnings
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }

            var lines = ["Patched '\(doc.title)' [\(doc.pages[doc.activePageIndex].name)]: \(report.appliedCount) ops applied (\(doc.elements.count) total elements)"]
            if !report.warnings.isEmpty {
                lines.append("Warnings:")
                lines.append(contentsOf: report.warnings.map { "  - \($0)" })
            }
            return NodaCLIResult(stdout: lines.joined(separator: "\n") + "\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private struct PageInfo: Encodable {
        var index: Int
        var id: String
        var name: String
        var elements: Int
        var active: Bool
    }

    private static func handlePage(
        _ args: [String],
        workspace: WorkspaceManager,
        notifyRunningApp: Bool
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda page <board> (--list | --add <name> | --select <name|index>) [--json]\n"
            )
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)

            if let newName = parsed.option("--add") {
                let page = BoardPage(name: newName, viewport: ViewportState(offset: Point2D(x: 90, y: 40), zoom: 1.0))
                doc.pages.append(page)
                doc.activePageID = page.id
                _ = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)
            } else if let sel = parsed.option("--select") {
                try selectPage(sel, in: &doc)
                _ = try saveAndNotify(document: &doc, to: url, workspace: workspace, notifyRunningApp: notifyRunningApp)
            }

            let infos = doc.pages.enumerated().map { idx, page in
                PageInfo(
                    index: idx + 1,
                    id: page.id.uuidString,
                    name: page.name,
                    elements: page.elements.count,
                    active: page.id == doc.activePageID
                )
            }

            if parsed.hasFlag("--json") {
                return NodaCLIResult(stdout: encodeJSONString(infos) + "\n")
            }

            let lines = infos.map {
                let star = $0.active ? "*" : " "
                return "\(star) \($0.index). \($0.name) (\($0.elements) elements)"
            }
            return NodaCLIResult(stdout: lines.joined(separator: "\n") + "\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private struct ExportResult: Encodable {
        var board: String
        var page: String
        var format: String
        var output: String
        var bytes: Int
    }

    private static func handleExport(_ args: [String], workspace: WorkspaceManager) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") || parsed.positionals.isEmpty {
            return NodaCLIResult(
                exitCode: parsed.positionals.isEmpty && !parsed.hasFlag("-h", "--help") ? 2 : 0,
                stdout: "Usage: noda export <board> --to <output.(png|svg|excalidraw|mermaid)> [--page <name|index>] [--scale <1|2>] [--dark] [--json]\n"
            )
        }

        guard let outPath = parsed.option("--to", "-o") else {
            return NodaCLIResult(exitCode: 2, stderr: "Error: Missing required --to <output-path> option.\n")
        }

        do {
            let url = try resolveBoardURL(parsed.positionals[0], workspace: workspace)
            var doc = try workspace.load(from: url)
            try selectPage(parsed.option("--page", "-p"), in: &doc)

            let outURL = URL(fileURLWithPath: (outPath as NSString).expandingTildeInPath)
            let ext = outURL.pathExtension.lowercased()
            try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            let data: Data
            let format: String
            switch ext {
            case "png":
                let scale = CGFloat(Double(parsed.option("--scale") ?? "2") ?? 2.0)
                let dark = parsed.hasFlag("--dark")
                guard let png = CanvasRenderer.renderPNGData(for: doc, scale: max(0.5, min(scale, 4.0)), systemDarkMode: dark) else {
                    return NodaCLIResult(exitCode: 1, stderr: "Error: Failed to render PNG.\n")
                }
                data = png
                format = "png"
            case "svg":
                let svg = SVGExporter.exportSVG(for: doc)
                data = Data(svg.utf8)
                format = "svg"
            case "excalidraw":
                data = try ExcalidrawCodec.exportData(from: doc)
                format = "excalidraw"
            case "mmd", "mermaid":
                let mmd = MermaidEngine.export(document: doc)
                data = Data(mmd.utf8)
                format = "mermaid"
            default:
                return NodaCLIResult(exitCode: 2, stderr: "Error: Unsupported export extension '.\(ext)'. Use .png, .svg, .excalidraw, or .mmd\n")
            }

            try data.write(to: outURL, options: .atomic)

            if parsed.hasFlag("--json") {
                let res = ExportResult(
                    board: doc.title,
                    page: doc.pages[doc.activePageIndex].name,
                    format: format,
                    output: outURL.path,
                    bytes: data.count
                )
                return NodaCLIResult(stdout: encodeJSONString(res) + "\n")
            }
            return NodaCLIResult(stdout: "Exported \(format.uppercased()) (\(data.count) bytes) -> \(outURL.path)\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    private static func handleOpen(
        _ args: [String],
        workspace: WorkspaceManager,
        openHandler: ((URL) -> Int32)?
    ) -> NodaCLIResult {
        let parsed = parseArgs(args)
        if parsed.hasFlag("-h", "--help") {
            return NodaCLIResult(stdout: "Usage: noda open [board] [--new-window]\n")
        }

        do {
            let targetURL: URL
            if let selector = parsed.positionals.first {
                targetURL = try resolveBoardURL(selector, workspace: workspace)
            } else if let latest = workspace.listBoards().first {
                targetURL = latest.url
            } else {
                return NodaCLIResult(exitCode: 1, stderr: "Error: No boards found in workspace.\n")
            }
            let code = openInApp(url: targetURL, newWindow: parsed.hasFlag("--new-window"), openHandler: openHandler)
            if code != 0 {
                return NodaCLIResult(exitCode: code, stderr: "Error: Failed to open \(targetURL.path) in Noda.app.\n")
            }
            return NodaCLIResult(stdout: "Opened \(targetURL.path)\n")
        } catch {
            return NodaCLIResult(exitCode: 1, stderr: "Error: \(error.localizedDescription)\n")
        }
    }

    // MARK: - Documentation & AI Schema

    public static let mainHelpText = """
    noda — Native macOS diagramming & whiteboard CLI for AI coding agents and humans

    USAGE:
      noda <command> [arguments] [options]

    COMMANDS:
      list      List boards in ~/Documents/Noda (or $NODA_WORKSPACE_DIR)
      read      Read a board as token-efficient semantic JSON, Mermaid, or summary
      create    Create a new .noda board (optionally seeded with Mermaid, mind map, table, or patch)
      mermaid   Render a Mermaid flowchart or mindmap onto a board
      mindmap   Generate a native multi-branch mind map from a Markdown outline
      table     Insert an editable native table from a Markdown pipe table
      patch     Apply surgical CanvasPatchBatch JSON edits (add/update/delete/connect/group/style)
      page      List, add, or switch pages in a multi-page workbook
      export    Export a board headless to .png, .svg, .excalidraw, or .mmd
      open      Open a board in Noda.app for interactive visual refinement
      schema    Print the CanvasPatchBatch JSON schema & examples for AI agents

    EXAMPLES:
      noda create "Payment Architecture" --style architectural --theme blueprint --mermaid @arch.mmd --open
      noda read "Payment Architecture" --format json
      noda patch "Payment Architecture" --file ops.json --open
      noda export "Payment Architecture" --to ./docs/arch.png --scale 2

    ENVIRONMENT:
      NODA_WORKSPACE_DIR   Override default ~/Documents/Noda workspace directory
    """

    public static let patchSchemaJSON = """
    {
      "description": "CanvasPatchBatch JSON format accepted by `noda patch` and `noda create --patch`",
      "topLevel": {
        "summary": "Short human-readable summary of this edit",
        "operations": ["CanvasOperation"]
      },
      "operations": {
        "createNode": {
          "required": ["op", "text"],
          "optional": ["ref", "kind", "role", "x", "y", "w", "h", "near", "placement", "stroke", "fill", "textColor", "verticalAlign", "notes", "tags", "linkURL"],
          "kinds": ["rectangle", "roundedRectangle", "ellipse", "diamond", "database", "stickyNote", "text", "frame"],
          "roles": ["client", "gateway", "service", "database", "cache", "queue", "storage", "aiModel", "decision", "note", "group", "dataTable"],
          "placements": ["right", "left", "above", "below"]
        },
        "updateNode": {
          "required": ["op", "target"],
          "optional": ["text", "role", "x", "y", "w", "h", "stroke", "fill", "textColor", "verticalAlign", "notes", "tags", "linkURL", "locked"]
        },
        "deleteNode": {
          "required": ["op", "target"]
        },
        "connect": {
          "required": ["op", "from", "to"],
          "optional": ["ref", "label", "routing", "dashed", "stroke"],
          "routings": ["curved", "straight", "orthogonal"]
        },
        "createMindMap": {
          "required": ["op", "text"],
          "optional": ["ref", "x", "y", "layout", "children"],
          "layouts": ["balanced", "rightTree", "downTree"]
        },
        "addMindMapChildren": {
          "required": ["op", "parent", "children"]
        },
        "createTable": {
          "required": ["op", "rows"],
          "optional": ["ref", "x", "y", "w", "h"]
        },
        "updateTableCell": {
          "required": ["op", "target", "row", "col", "value"]
        },
        "groupInFrame": {
          "required": ["op", "targets"],
          "optional": ["ref", "text", "stroke", "fill"]
        },
        "setBoardStyle": {
          "required": ["op"],
          "optional": ["renderStyle", "theme", "background"],
          "renderStyles": ["sketchy", "architectural"],
          "themes": ["adaptive", "paper", "pureWhite", "sage", "mist", "blueprint", "midnight"],
          "backgrounds": ["dots", "grid", "isometric", "lined", "plain"]
        }
      },
      "colors": ["ink", "white", "slate", "red", "orange", "amber", "green", "teal", "blue", "indigo", "purple", "pink", "fillBlue", "fillGreen", "fillYellow", "fillOrange", "fillRed", "fillPurple", "fillTeal", "fillSlate", "fillWhite", "clear", "#RRGGBB"],
      "example": {
        "summary": "Add Redis cache between API Gateway and Postgres",
        "operations": [
          { "op": "createNode", "ref": "cache", "kind": "roundedRectangle", "role": "cache", "text": "Redis Cache", "near": "n2", "placement": "right", "stroke": "orange", "fill": "fillOrange" },
          { "op": "connect", "from": "n2", "to": "cache", "label": "read-through", "routing": "orthogonal" },
          { "op": "groupInFrame", "targets": ["n2", "cache"], "text": "Data Layer" }
        ]
      }
    }
    """
}
