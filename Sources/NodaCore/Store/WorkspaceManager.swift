import AppKit
import CryptoKit
import Foundation

public struct BoardFolder: Identifiable, Hashable, Sendable {
    public var id: String { relativePath }
    public var name: String
    public var url: URL
    public var relativePath: String
    public var boardCount: Int
    public var children: [BoardFolder]

    public init(
        name: String,
        url: URL,
        relativePath: String,
        boardCount: Int = 0,
        children: [BoardFolder] = []
    ) {
        self.name = name
        self.url = url
        self.relativePath = relativePath
        self.boardCount = boardCount
        self.children = children
    }
}

public struct PageSummary: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var elementCount: Int

    public init(id: UUID, name: String, elementCount: Int) {
        self.id = id
        self.name = name
        self.elementCount = elementCount
    }
}

public struct BoardSummary: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var url: URL
    public var folderPath: String
    public var updatedAt: Date
    public var elementCount: Int
    public var pageCount: Int
    public var pages: [PageSummary]
    public var renderStyle: RenderStyle
    public var themePreset: CanvasThemePreset
    public var isPinned: Bool
    public var isExternal: Bool

    public init(
        id: UUID,
        title: String,
        url: URL,
        folderPath: String = "",
        updatedAt: Date,
        elementCount: Int,
        pageCount: Int = 1,
        pages: [PageSummary] = [],
        renderStyle: RenderStyle,
        themePreset: CanvasThemePreset = .paper,
        isPinned: Bool = false,
        isExternal: Bool = false
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.folderPath = folderPath
        self.updatedAt = updatedAt
        self.elementCount = elementCount
        self.pageCount = pageCount
        self.pages = pages
        self.renderStyle = renderStyle
        self.themePreset = themePreset
        self.isPinned = isPinned
        self.isExternal = isExternal
    }
}

/// Hierarchical Project -> Board -> Page node for the sidebar outline.
public struct BoardProjectGroup: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var subtitle: String?
    public var folderPath: String?
    public var isExternal: Bool
    public var boards: [BoardSummary]

    public init(
        id: String,
        name: String,
        subtitle: String? = nil,
        folderPath: String? = nil,
        isExternal: Bool = false,
        boards: [BoardSummary] = []
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.folderPath = folderPath
        self.isExternal = isExternal
        self.boards = boards
    }
}

public struct CrossBoardSearchHit: Identifiable, Hashable, Sendable {
    public var id: String { "\(boardURL.path)::\(pageID?.uuidString ?? "p")::\(elementID?.uuidString ?? "board")" }
    public var boardTitle: String
    public var boardURL: URL
    public var pageID: UUID?
    public var pageName: String?
    public var elementID: UUID?
    public var snippet: String
    public var elementKind: ElementKind?
}

private final class SummaryMetadataCache: @unchecked Sendable {
    struct Entry {
        var modTime: TimeInterval
        var fileSize: Int
        var folderPath: String
        var isExternal: Bool
        var summary: BoardSummary
    }

    private let lock = NSLock()
    private var entries: [String: Entry] = [:]

    func get(path: String, modTime: TimeInterval, fileSize: Int, folderPath: String, isExternal: Bool) -> BoardSummary? {
        lock.lock()
        defer { lock.unlock() }
        guard let e = entries[path],
              e.modTime == modTime,
              e.fileSize == fileSize,
              e.folderPath == folderPath,
              e.isExternal == isExternal else {
            return nil
        }
        return e.summary
    }

    func set(path: String, entry: Entry) {
        lock.lock()
        entries[path] = entry
        lock.unlock()
    }

    func remove(path: String) {
        lock.lock()
        entries.removeValue(forKey: path)
        lock.unlock()
    }

    func removeAll() {
        lock.lock()
        entries.removeAll()
        lock.unlock()
    }
}

/// Manages the local-first `~/Documents/Noda` workspace with nested folders, thumbnails, and full-text search.
public final class WorkspaceManager: Sendable {
    public let rootURL: URL
    public let thumbnailCacheURL: URL
    private let summaryCache = SummaryMetadataCache()
    private static let reservedFolders: Set<String> = ["Skills", ".thumbnails"]

    public init(rootURL: URL? = nil, thumbnailCacheURL: URL? = nil) {
        if let rootURL {
            self.rootURL = rootURL
        } else if let envDir = ProcessInfo.processInfo.environment["NODA_WORKSPACE_DIR"], !envDir.isEmpty {
            self.rootURL = URL(fileURLWithPath: (envDir as NSString).expandingTildeInPath, isDirectory: true)
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
            self.rootURL = docs.appendingPathComponent("Noda", isDirectory: true)
        }
        if let thumbnailCacheURL {
            self.thumbnailCacheURL = thumbnailCacheURL
        } else {
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.thumbnailCacheURL = caches
                .appendingPathComponent("app.noda.mac", isDirectory: true)
                .appendingPathComponent("thumbnails", isDirectory: true)
        }
    }

    public func ensureWorkspaceDirectory() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
    }

    /// Recursively lists all `.noda` boards across the workspace and its nested folders.
    public func listBoards() -> [BoardSummary] {
        try? ensureWorkspaceDirectory()
        var summaries: [BoardSummary] = []
        collectBoards(in: rootURL, relativePrefix: "", into: &summaries)
        return summaries.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
            return $0.updatedAt > $1.updatedAt
        }
    }

    /// Builds a nested tree of user folders inside the workspace (excluding reserved `Skills` folder).
    public func listFolders() -> [BoardFolder] {
        try? ensureWorkspaceDirectory()
        return collectFolders(in: rootURL, relativePrefix: "")
    }

    /// Returns flat list of all folders (for "Move to Folder…" menus).
    public func flatFolders() -> [BoardFolder] {
        var flat: [BoardFolder] = []
        func walk(_ list: [BoardFolder]) {
            for f in list {
                flat.append(f)
                walk(f.children)
            }
        }
        walk(listFolders())
        return flat
    }

    @discardableResult
    public func createFolder(name: String, parentRelativePath: String = "") throws -> URL {
        try ensureWorkspaceDirectory()
        let clean = sanitizeFileName(name)
        guard !clean.isEmpty, !Self.reservedFolders.contains(clean) else {
            throw NSError(domain: "NodaWorkspace", code: 1, userInfo: [NSLocalizedDescriptionKey: L10n.t("文件夹名称无效")])
        }
        let parentURL = parentRelativePath.isEmpty
            ? rootURL
            : rootURL.appendingPathComponent(parentRelativePath, isDirectory: true)
        let target = parentURL.appendingPathComponent(clean, isDirectory: true)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        return target
    }

    @discardableResult
    public func renameFolder(at url: URL, to newName: String) throws -> URL {
        let clean = sanitizeFileName(newName)
        guard !clean.isEmpty, !Self.reservedFolders.contains(clean) else {
            throw NSError(domain: "NodaWorkspace", code: 2, userInfo: [NSLocalizedDescriptionKey: L10n.t("文件夹名称无效")])
        }
        let target = url.deletingLastPathComponent().appendingPathComponent(clean, isDirectory: true)
        guard target != url else { return url }
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }

    public func deleteFolder(at url: URL) throws {
        guard url.standardizedFileURL != rootURL.standardizedFileURL else { return }
        try FileManager.default.removeItem(at: url)
    }

    @discardableResult
    public func moveBoard(from sourceURL: URL, toFolderRelativePath folderPath: String) throws -> URL {
        let targetDir = folderPath.isEmpty
            ? rootURL
            : rootURL.appendingPathComponent(folderPath, isDirectory: true)
        try FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
        let dest = targetDir.appendingPathComponent(sourceURL.lastPathComponent)
        guard dest.standardizedFileURL != sourceURL.standardizedFileURL else { return sourceURL }
        if FileManager.default.fileExists(atPath: dest.path) {
            let base = sourceURL.deletingPathExtension().lastPathComponent
            let unique = targetDir.appendingPathComponent("\(base)-\(UUID().uuidString.prefix(4)).\(BoardDocument.fileExtension)")
            try FileManager.default.moveItem(at: sourceURL, to: unique)
            return unique
        }
        try FileManager.default.moveItem(at: sourceURL, to: dest)
        return dest
    }

    public func save(_ document: BoardDocument, to url: URL? = nil, inFolder folderPath: String = "") throws -> URL {
        try ensureWorkspaceDirectory()
        let targetURL = (url ?? defaultURL(for: document, inFolder: folderPath)).standardizedFileURL
        let parentDir = targetURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
        let data = try document.encodeJSON()
        try data.write(to: targetURL, options: .atomic)
        invalidateThumbnail(for: targetURL)
        cacheSummary(for: document, at: targetURL, fileSize: data.count)
        return targetURL
    }

    public func load(from url: URL) throws -> BoardDocument {
        let data = try Data(contentsOf: url)
        if url.pathExtension.lowercased() == "excalidraw" {
            let name = url.deletingPathExtension().lastPathComponent
            return try ExcalidrawCodec.importDocument(from: data, title: name)
        }
        return try BoardDocument.decodeJSON(from: data)
    }

    public func deleteBoard(at url: URL) throws {
        let stdURL = url.standardizedFileURL
        try FileManager.default.removeItem(at: stdURL)
        summaryCache.remove(path: stdURL.path)
        invalidateThumbnail(for: stdURL)
    }

    /// Builds a `BoardSummary` purely from an in-memory `BoardDocument` (zero disk I/O).
    public func makeSummary(for document: BoardDocument, at url: URL) -> BoardSummary {
        let stdURL = url.standardizedFileURL
        let external = !isInsideWorkspace(stdURL)
        let folder = external
            ? stdURL.deletingLastPathComponent().lastPathComponent
            : relativeFolderPath(forFile: stdURL)
        let totalCount = document.pages.reduce(0) { $0 + $1.elements.count }
        let pinned: Bool
        if case .bool(let b) = document.metadata["pinned"] { pinned = b } else { pinned = false }
        let pageSummaries = document.pages.map { PageSummary(id: $0.id, name: $0.name, elementCount: $0.elements.count) }
        return BoardSummary(
            id: document.id,
            title: document.title,
            url: stdURL,
            folderPath: folder,
            updatedAt: document.updatedAt,
            elementCount: totalCount,
            pageCount: document.pages.count,
            pages: pageSummaries,
            renderStyle: document.renderStyle,
            themePreset: document.themePreset,
            isPinned: pinned,
            isExternal: external
        )
    }

    private func cacheSummary(for document: BoardDocument, at url: URL, fileSize: Int) {
        let stdURL = url.standardizedFileURL
        let vals = try? stdURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let mtime = vals?.contentModificationDate?.timeIntervalSince1970 ?? Date().timeIntervalSince1970
        let size = vals?.fileSize ?? fileSize
        let summary = makeSummary(for: document, at: stdURL)
        summaryCache.set(
            path: stdURL.path,
            entry: .init(
                modTime: mtime,
                fileSize: size,
                folderPath: summary.folderPath,
                isExternal: summary.isExternal,
                summary: summary
            )
        )
    }

    @discardableResult
    public func duplicateBoard(at url: URL) throws -> URL {
        var doc = try load(from: url)
        doc.id = UUID()
        doc.title = L10n.f("%@ 副本", doc.title)
        doc.updatedAt = Date()
        let folderRel = relativeFolderPath(forFile: url)
        return try save(doc, to: nil, inFolder: folderRel)
    }

    public func defaultURL(for document: BoardDocument, inFolder folderPath: String = "") -> URL {
        let safeName = sanitizeFileName(document.title)
        let prefix = safeName.isEmpty ? L10n.t("画板") : String(safeName.prefix(40))
        let shortID = String(document.id.uuidString.prefix(8))
        let dir = folderPath.isEmpty
            ? rootURL
            : rootURL.appendingPathComponent(folderPath, isDirectory: true)
        return dir.appendingPathComponent("\(prefix)-\(shortID).\(BoardDocument.fileExtension)")
    }

    public func isInsideWorkspace(_ fileURL: URL) -> Bool {
        let rootPath = rootURL.standardizedFileURL.path
        let filePath = fileURL.standardizedFileURL.path
        let normalizedRoot = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        return filePath.hasPrefix(normalizedRoot)
    }

    public func relativeFolderPath(forFile fileURL: URL) -> String {
        guard isInsideWorkspace(fileURL) else { return "" }
        let rootPath = rootURL.standardizedFileURL.path
        let dirPath = fileURL.deletingLastPathComponent().standardizedFileURL.path
        guard dirPath.count > rootPath.count else { return "" }
        return String(dirPath.dropFirst(rootPath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    /// Reads lightweight board & page metadata for any `.noda` file (stat-cached to avoid redundant JSON decoding).
    public func boardSummary(for url: URL) -> BoardSummary? {
        let stdURL = url.standardizedFileURL
        guard stdURL.pathExtension.lowercased() == BoardDocument.fileExtension else {
            return nil
        }
        let external = !isInsideWorkspace(stdURL)
        let folder = external
            ? stdURL.deletingLastPathComponent().lastPathComponent
            : relativeFolderPath(forFile: stdURL)
        let vals = try? stdURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let mtime = vals?.contentModificationDate?.timeIntervalSince1970
        let size = vals?.fileSize
        if let mtime, let size,
           let cached = summaryCache.get(path: stdURL.path, modTime: mtime, fileSize: size, folderPath: folder, isExternal: external) {
            return cached
        }
        guard let data = try? Data(contentsOf: stdURL),
              let doc = try? BoardDocument.decodeJSON(from: data) else {
            return nil
        }
        let summary = makeSummary(for: doc, at: stdURL)
        if let mtime {
            summaryCache.set(
                path: stdURL.path,
                entry: .init(
                    modTime: mtime,
                    fileSize: size ?? data.count,
                    folderPath: folder,
                    isExternal: external,
                    summary: summary
                )
            )
        }
        return summary
    }

    // MARK: - Cached Native Board Thumbnails for Gallery View

    public func thumbnailPNGData(for summary: BoardSummary) -> Data? {
        let key = thumbnailCacheFile(for: summary.url, updatedAt: summary.updatedAt)
        if let cached = try? Data(contentsOf: key) {
            return cached
        }
        guard let doc = try? load(from: summary.url) else { return nil }
        guard let png = CanvasRenderer.renderPNGData(for: doc, scale: 0.65, systemDarkMode: false) else { return nil }
        try? FileManager.default.createDirectory(at: thumbnailCacheURL, withIntermediateDirectories: true)
        try? png.write(to: key, options: .atomic)
        return png
    }

    public func invalidateThumbnail(for boardURL: URL) {
        let prefix = pathHash(for: boardURL)
        guard let files = try? FileManager.default.contentsOfDirectory(at: thumbnailCacheURL, includingPropertiesForKeys: nil) else {
            return
        }
        for file in files where file.lastPathComponent.hasPrefix(prefix) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func thumbnailCacheFile(for url: URL, updatedAt: Date) -> URL {
        let stamp = Int(updatedAt.timeIntervalSince1970)
        return thumbnailCacheURL.appendingPathComponent("\(pathHash(for: url))-\(stamp).png")
    }

    private func pathHash(for url: URL) -> String {
        let digest = SHA256.hash(data: Data(url.standardizedFileURL.path.utf8))
        return digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Cross-Board Full-Text Search

    public func searchAcrossBoards(query: String) -> [CrossBoardSearchHit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let needle = trimmed.lowercased()

        var hits: [CrossBoardSearchHit] = []
        for summary in listBoards() {
            guard let doc = try? load(from: summary.url) else { continue }
            if doc.title.lowercased().contains(needle) || summary.folderPath.lowercased().contains(needle) {
                hits.append(
                    CrossBoardSearchHit(
                        boardTitle: doc.title,
                        boardURL: summary.url,
                        pageID: doc.activePageID,
                        pageName: nil,
                        elementID: nil,
                        snippet: L10n.f("画板：%@", doc.title),
                        elementKind: nil
                    )
                )
            }
            for (page, el) in doc.allElementsAcrossPages {
                let textMatch = el.text.lowercased().contains(needle)
                let notesMatch = !el.notes.isEmpty && el.notes.lowercased().contains(needle)
                let roleMatch = el.semanticRole?.chineseName.lowercased().contains(needle) == true
                    || el.semanticRole?.rawValue.lowercased().contains(needle) == true
                let tableText = el.tableData?.allSearchableText() ?? ""
                let tableMatch = !tableText.isEmpty && tableText.lowercased().contains(needle)
                let tagMatch = el.tags.contains { $0.lowercased().contains(needle) }
                if textMatch || notesMatch || roleMatch || tableMatch || tagMatch {
                    let snippet: String
                    if tableMatch, let table = el.tableData {
                        let matchedCells = table.rows.flatMap { $0 }.filter { $0.lowercased().contains(needle) }
                        let preview = matchedCells.isEmpty ? String(tableText.prefix(48)) : matchedCells.prefix(3).joined(separator: " · ")
                        snippet = L10n.f("表格：%@", preview)
                    } else if notesMatch && !textMatch {
                        snippet = L10n.f("备注(%@)：%@", String(el.text.prefix(12)), String(el.notes.replacingOccurrences(of: "\n", with: " ").prefix(42)))
                    } else if !el.text.isEmpty {
                        snippet = el.text.replacingOccurrences(of: "\n", with: " ")
                    } else {
                        snippet = "#\(el.tags.joined(separator: " #"))"
                    }
                    hits.append(
                        CrossBoardSearchHit(
                            boardTitle: doc.title,
                            boardURL: summary.url,
                            pageID: page.id,
                            pageName: page.name,
                            elementID: el.id,
                            snippet: snippet,
                            elementKind: el.kind
                        )
                    )
                }
            }
        }
        return hits
    }

    // MARK: - Private Recursive Scanners

    private func collectBoards(in dir: URL, relativePrefix: String, into result: inout [BoardSummary]) {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        for url in urls {
            let vals = try? url.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey])
            let isDir = vals?.isDirectory ?? false
            if isDir {
                let name = url.lastPathComponent
                if relativePrefix.isEmpty && Self.reservedFolders.contains(name) { continue }
                let nextPrefix = relativePrefix.isEmpty ? name : "\(relativePrefix)/\(name)"
                collectBoards(in: url, relativePrefix: nextPrefix, into: &result)
            } else if url.pathExtension.lowercased() == BoardDocument.fileExtension {
                let stdURL = url.standardizedFileURL
                let mtime = vals?.contentModificationDate?.timeIntervalSince1970
                let size = vals?.fileSize
                if let mtime, let size,
                   let cached = summaryCache.get(path: stdURL.path, modTime: mtime, fileSize: size, folderPath: relativePrefix, isExternal: false) {
                    result.append(cached)
                    continue
                }
                if let data = try? Data(contentsOf: stdURL),
                   let doc = try? BoardDocument.decodeJSON(from: data) {
                    let summary = makeSummary(for: doc, at: stdURL)
                    if let mtime {
                        summaryCache.set(
                            path: stdURL.path,
                            entry: .init(
                                modTime: mtime,
                                fileSize: size ?? data.count,
                                folderPath: relativePrefix,
                                isExternal: false,
                                summary: summary
                            )
                        )
                    }
                    result.append(summary)
                }
            }
        }
    }

    private func collectFolders(in dir: URL, relativePrefix: String) -> [BoardFolder] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var folders: [BoardFolder] = []
        for url in urls {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let name = url.lastPathComponent
            if relativePrefix.isEmpty && Self.reservedFolders.contains(name) { continue }
            let rel = relativePrefix.isEmpty ? name : "\(relativePrefix)/\(name)"
            let children = collectFolders(in: url, relativePrefix: rel)
            var directCount = 0
            if let contents = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                directCount = contents.filter { $0.pathExtension.lowercased() == BoardDocument.fileExtension }.count
            }
            let totalCount = directCount + children.reduce(0) { $0 + $1.boardCount }
            folders.append(
                BoardFolder(
                    name: name,
                    url: url,
                    relativePath: rel,
                    boardCount: totalCount,
                    children: children
                )
            )
        }
        return folders.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func sanitizeFileName(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
