import AppKit
import NodaCore
import SwiftUI

/// Coordinates all open Noda windows so `noda open` / `noda --open` and Finder double-clicks
/// focus & reload an already-open board instead of spawning duplicate windows.
@MainActor
final class BoardWindowCoordinator {
    static let shared = BoardWindowCoordinator()

    private struct WindowEntry {
        weak var window: NSWindow?
        weak var store: BoardStore?
        var isPrimary: Bool
    }

    private var entries: [UUID: WindowEntry] = [:]

    private init() {}

    var activeStore: BoardStore? {
        pruneClosed()
        return entries.values.first(where: { $0.window?.isKeyWindow == true })?.store
            ?? entries.values.first(where: { $0.isPrimary })?.store
            ?? entries.values.first?.store
    }

    func register(id: UUID, window: NSWindow, store: BoardStore, isPrimary: Bool) {
        pruneClosed()
        entries[id] = WindowEntry(window: window, store: store, isPrimary: isPrimary)
        syncWindowChrome(window: window, store: store)
    }

    func unregister(id: UUID) {
        entries.removeValue(forKey: id)
    }

    func syncWindowChrome(window: NSWindow, store: BoardStore) {
        let title = store.document.title.trimmingCharacters(in: .whitespacesAndNewlines)
        window.title = title.isEmpty ? L10n.t("诺达画板") : title
        window.representedURL = store.currentFileURL
    }

    /// Opens or focuses `url`.
    /// - If any open window already shows `url`, focuses that window and live-reloads it (zero new windows).
    /// - Otherwise, opens in a new independent window if `newWindow == true`, or reuses the active/primary window.
    func open(url: URL, newWindow: Bool, openSecondaryWindow: (URL) -> Void) {
        pruneClosed()
        let stdURL = url.standardizedFileURL

        // 1. Reuse & focus any existing window already showing this board
        for entry in entries.values {
            guard let store = entry.store, let window = entry.window else { continue }
            if store.currentFileURL?.standardizedFileURL == stdURL {
                store.reloadFromExternalChange(at: stdURL)
                focus(window)
                return
            }
        }

        // 2. Explicit new window requested
        if newWindow {
            openSecondaryWindow(stdURL)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        // 3. Reuse key or primary window
        let target = entries.values.first(where: { $0.window?.isKeyWindow == true && $0.store != nil })
            ?? entries.values.first(where: { $0.isPrimary && $0.store != nil })
            ?? entries.values.first(where: { $0.store != nil })

        if let target, let store = target.store, let window = target.window {
            store.openBoard(at: stdURL)
            syncWindowChrome(window: window, store: store)
            focus(window)
        } else {
            openSecondaryWindow(stdURL)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    /// Broadcasts an external file modification (e.g. from `noda patch`) to all open windows.
    func handleExternalChange(at url: URL) {
        pruneClosed()
        for entry in entries.values {
            entry.store?.reloadFromExternalChange(at: url)
            if let window = entry.window, let store = entry.store {
                syncWindowChrome(window: window, store: store)
            }
        }
    }

    /// Saves all open boards cleanly before app termination.
    func saveAllBoards() {
        pruneClosed()
        for entry in entries.values {
            entry.store?.saveCurrentBoard(silent: true)
        }
    }

    private func focus(_ window: NSWindow) {
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func pruneClosed() {
        entries = entries.filter { $0.value.window != nil && $0.value.store != nil }
    }
}

/// Bridges a SwiftUI window scene to its backing `NSWindow` so we can track windows
/// and keep native window titles + represented file URLs synchronized.
struct WindowAccessorView: NSViewRepresentable {
    let windowID: UUID
    let store: BoardStore
    let isPrimary: Bool
    let title: String
    let fileURL: URL?

    func makeNSView(context: Context) -> WindowObserverNSView {
        let view = WindowObserverNSView()
        view.windowID = windowID
        view.store = store
        view.isPrimary = isPrimary
        return view
    }

    func updateNSView(_ nsView: WindowObserverNSView, context: Context) {
        nsView.windowID = windowID
        nsView.store = store
        nsView.isPrimary = isPrimary
        if let window = nsView.window {
            BoardWindowCoordinator.shared.register(id: windowID, window: window, store: store, isPrimary: isPrimary)
        }
    }
}

final class WindowObserverNSView: NSView {
    var windowID: UUID = UUID()
    weak var store: BoardStore?
    var isPrimary: Bool = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window, let store {
            MainActor.assumeIsolated {
                BoardWindowCoordinator.shared.register(id: windowID, window: window, store: store, isPrimary: isPrimary)
            }
        } else {
            let id = windowID
            MainActor.assumeIsolated {
                BoardWindowCoordinator.shared.unregister(id: id)
            }
        }
    }
}
