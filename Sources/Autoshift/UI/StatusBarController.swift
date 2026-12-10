import AppKit
import Foundation

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let coordinator: AppCoordinator
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var lastRenderedPaused: Bool?
    private var lastRenderedLanguage: AppLanguage?
    private var menuIconCache: [String: NSImage] = [:]
    private var badgeImages: [String: NSImage] = [:]
    private var restoreIconTask: Task<Void, Never>?
    private var language: AppLanguage { coordinator.config.language }

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        super.init()
        menu.delegate = self
        updateVisibilityAndAppearance()
    }

    deinit {
        restoreIconTask?.cancel()
    }

    func updateVisibilityAndAppearance() {
        if coordinator.config.hideMenuBarIcon {
            restoreIconTask?.cancel()
            restoreIconTask = nil
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
                lastRenderedPaused = nil
            }
            return
        }

        let item: NSStatusItem
        if let existing = statusItem {
            item = existing
        } else {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.menu = menu
            statusItem = item
            lastRenderedPaused = nil
        }

        guard restoreIconTask == nil, let button = item.button else { return }
        let isPaused = coordinator.config.isPaused

        if lastRenderedPaused != isPaused || lastRenderedLanguage != language {
            button.title = ""
            button.imagePosition = .imageOnly
            button.image = isPaused ? Self.cachedPausedIcon : Self.cachedMenuBarIcon
            button.appearsDisabled = isPaused
            button.toolTip = isPaused ? language.text("menu.pausedIcon") : "Autoshift"
            button.setAccessibilityLabel(button.toolTip)
            lastRenderedPaused = isPaused
            lastRenderedLanguage = language
        }
    }

    func showInputSource(_ info: InputSourceInfo) -> Bool {
        guard let item = statusItem, item.isVisible, let button = item.button else { return false }
        restoreIconTask?.cancel()
        let image = badgeImages[info.shortBadge] ?? Self.badgeImage(info.shortBadge)
        badgeImages[info.shortBadge] = image
        button.image = image
        button.appearsDisabled = false
        button.toolTip = "Autoshift · \(info.localizedName)"
        button.setAccessibilityLabel(button.toolTip)
        lastRenderedPaused = nil

        restoreIconTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(1500))) != nil else { return }
            self?.clearInputSource()
        }
        return true
    }

    func clearInputSource() {
        guard let restoreIconTask else { return }
        restoreIconTask.cancel()
        self.restoreIconTask = nil
        updateVisibilityAndAppearance()
    }

    private static func badgeImage(_ badge: String) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let image = NSImage(size: size, flipped: false) { bounds in
            let text = badge as NSString
            let font = NSFont.systemFont(ofSize: 12, weight: .semibold)
            let width = text.size(withAttributes: [.font: font]).width
            let fittedFont = NSFont.systemFont(ofSize: 12 * min(1, (bounds.width - 1) / max(width, 1)), weight: .semibold)
            let attributes: [NSAttributedString.Key: Any] = [.font: fittedFont, .foregroundColor: NSColor.black]
            let textSize = text.size(withAttributes: attributes)
            text.draw(at: NSPoint(x: (bounds.width - textSize.width) / 2, y: (bounds.height - textSize.height) / 2),
                      withAttributes: attributes)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static let cachedPausedIcon: NSImage? = {
        let symbol = NSImage(systemSymbolName: "pause.circle", accessibilityDescription: nil)
        symbol?.isTemplate = true
        return symbol
    }()

    private static let cachedMenuBarIcon: NSImage = {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Tactile keycap outline
            let outerRect = NSRect(x: 1.4, y: 1.8, width: 15.2, height: 14.4)
            let outerPath = NSBezierPath(roundedRect: outerRect, xRadius: 3.6, yRadius: 3.6)
            outerPath.lineWidth = 1.4
            outerPath.stroke()

            // Subtle bottom keycap bevel line
            let bevel = NSBezierPath()
            bevel.move(to: NSPoint(x: 4.0, y: 3.5))
            bevel.line(to: NSPoint(x: 14.0, y: 3.5))
            bevel.lineWidth = 1.0
            bevel.lineCapStyle = .round
            NSColor.black.withAlphaComponent(0.45).setStroke()
            bevel.stroke()

            // Crisp Shift (⇧) glyph centered inside keycap
            NSColor.black.setStroke()
            let shiftPath = NSBezierPath()
            let cx: CGFloat = 9.0
            shiftPath.move(to: NSPoint(x: cx, y: 13.7))
            shiftPath.line(to: NSPoint(x: cx + 3.8, y: 9.7))
            shiftPath.line(to: NSPoint(x: cx + 1.55, y: 9.7))
            shiftPath.line(to: NSPoint(x: cx + 1.55, y: 5.8))
            shiftPath.line(to: NSPoint(x: cx - 1.55, y: 5.8))
            shiftPath.line(to: NSPoint(x: cx - 1.55, y: 9.7))
            shiftPath.line(to: NSPoint(x: cx - 3.8, y: 9.7))
            shiftPath.close()
            shiftPath.lineWidth = 1.3
            shiftPath.lineJoinStyle = .round
            shiftPath.lineCapStyle = .round
            shiftPath.stroke()

            // Tiny status dot at top-left corner of keycap
            NSBezierPath(ovalIn: NSRect(x: 3.4, y: 12.6, width: 1.8, height: 1.8)).fill()

            return true
        }
        image.isTemplate = true
        return image
    }()

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let currentName = coordinator.inputSourceManager.currentSource?.localizedName ?? language.text("menu.unknownInput")
        let statusText = coordinator.config.isPaused ? language.text("menu.pausedInput", currentName) : language.text("menu.currentInput", currentName)
        let headerItem = NSMenuItem()
        headerItem.view = makeStatusHeaderView(text: statusText)
        menu.addItem(headerItem)

        menu.addItem(.separator())

        let toggleTitle = coordinator.config.isPaused ? language.text("menu.resume") : language.text("menu.pause")
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(togglePaused), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        if let app = coordinator.activeApp, app.bundleIdentifier != Bundle.main.bundleIdentifier {
            let quickMenu = NSMenu()
            let boundSourceID = coordinator.boundInputSourceID(for: app.bundleIdentifier)

            for source in coordinator.inputSourceManager.availableSources {
                let sourceItem = NSMenuItem(
                    title: source.localizedName,
                    action: #selector(quickBindSelected(_:)),
                    keyEquivalent: ""
                )
                sourceItem.target = self
                sourceItem.representedObject = source.id
                sourceItem.image = cachedMenuIcon(for: source.id)
                if boundSourceID == source.id {
                    sourceItem.state = .on
                }
                quickMenu.addItem(sourceItem)
            }
            let bindParent = NSMenuItem(title: language.text("menu.bind", app.appName), action: nil, keyEquivalent: "")
            bindParent.submenu = quickMenu
            menu.addItem(bindParent)
        }

        menu.addItem(.separator())

        let prefsItem = NSMenuItem(title: language.text("menu.settings"), action: #selector(openPreferences), keyEquivalent: "")
        prefsItem.target = self
        menu.addItem(prefsItem)

        let quitItem = NSMenuItem(title: language.text("common.quit"), action: #selector(quitApp), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func makeStatusHeaderView(text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.menuFont(ofSize: 0)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 22))
        container.autoresizingMask = [.width]
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        return container
    }

    private func cachedMenuIcon(for sourceID: String) -> NSImage? {
        if let cached = menuIconCache[sourceID] {
            return cached
        }
        guard let icon = coordinator.inputSourceManager.icon(for: sourceID),
              let copy = icon.copy() as? NSImage else {
            return nil
        }
        copy.size = NSSize(width: 16, height: 16)
        menuIconCache[sourceID] = copy
        return copy
    }

    @objc private func togglePaused() {
        coordinator.togglePaused()
    }

    @objc private func quickBindSelected(_ sender: NSMenuItem) {
        guard let sourceID = sender.representedObject as? String else { return }
        coordinator.quickBindCurrentApp(to: sourceID)
    }

    @objc private func openPreferences() {
        coordinator.onOpenPreferences?()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
