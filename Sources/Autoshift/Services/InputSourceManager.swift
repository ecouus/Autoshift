import AppKit
import Carbon
import Foundation

@MainActor
final class InputSourceManager: ObservableObject {
    @Published private(set) var availableSources: [InputSourceInfo] = []
    @Published private(set) var currentSource: InputSourceInfo?

    var onInputSourceChanged: ((InputSourceInfo) -> Void)?

    private var infoByID: [String: InputSourceInfo] = [:]
    private var iconCache: [String: NSImage] = [:]
    private var switchGeneration: UInt64 = 0
    private var pendingTargetID: String?
    private var distributedObserver: NSObjectProtocol?
    private var enabledListObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    init() {
        refreshAvailableSources()
        refreshCurrentSource(notify: false)
        startObservingSystemChanges()
    }

    deinit {
        if let distributedObserver {
            DistributedNotificationCenter.default().removeObserver(distributedObserver)
        }
        if let enabledListObserver {
            DistributedNotificationCenter.default().removeObserver(enabledListObserver)
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    // MARK: - Discovery

    func refreshAvailableSources() {
        let filter: CFDictionary = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as Any,
            kTISPropertyInputSourceIsSelectCapable as String: true,
            kTISPropertyInputSourceIsEnabled as String: true
        ] as CFDictionary

        guard let cfList = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
            availableSources = []
            infoByID.removeAll()
            return
        }

        var result: [InputSourceInfo] = []
        var newInfoByID: [String: InputSourceInfo] = [:]

        for source in cfList {
            guard let info = makeInfo(from: source), newInfoByID[info.id] == nil else {
                continue
            }
            newInfoByID[info.id] = info
            result.append(info)
            cacheIconIfNeeded(for: info)
        }

        infoByID = newInfoByID

        // Keep ASCII/English sources first, then sort by localized name.
        availableSources = result.sorted { lhs, rhs in
            if lhs.isASCII != rhs.isASCII {
                return lhs.isASCII && !rhs.isASCII
            }
            return lhs.localizedName.localizedCompare(rhs.localizedName) == .orderedAscending
        }
    }

    func refreshCurrentSource(notify: Bool = true) {
        guard let currentTIS = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let idPtr = TISGetInputSourceProperty(currentTIS, kTISPropertyInputSourceID) else {
            return
        }
        let id = Unmanaged<CFString>.fromOpaque(idPtr).takeUnretainedValue() as String

        // Fast O(1) lookup from cached metadata when already known
        let info: InputSourceInfo
        if let cached = infoByID[id] {
            info = cached
        } else if let parsed = makeInfo(from: currentTIS) {
            info = parsed
            infoByID[id] = parsed
            cacheIconIfNeeded(for: parsed)
        } else {
            return
        }

        if pendingTargetID == info.id {
            pendingTargetID = nil
            switchGeneration &+= 1
        }

        let changed = currentSource?.id != info.id
        if currentSource != info {
            currentSource = info
        }
        if notify && changed {
            onInputSourceChanged?(info)
        }
    }

    func info(for id: String) -> InputSourceInfo? {
        if let cached = infoByID[id] {
            return cached
        }
        if currentSource?.id == id {
            return currentSource
        }
        return nil
    }

    func icon(for id: String) -> NSImage? {
        if let cached = iconCache[id] {
            return cached
        }
        if let existing = info(for: id) {
            cacheIconIfNeeded(for: existing)
            return iconCache[id]
        }
        if let source = findTISSource(id: id), let info = makeInfo(from: source) {
            infoByID[id] = info
            cacheIconIfNeeded(for: info)
            return iconCache[id]
        }
        return nil
    }

    // MARK: - Switching

    func cancelPendingSwitch() {
        pendingTargetID = nil
        switchGeneration &+= 1
    }

    @discardableResult
    func selectInputSource(
        id: String,
        delayMs: Int = 0,
        retryCount: Int = 1
    ) -> Bool {
        guard !id.isEmpty else {
            return false
        }

        cancelPendingSwitch()
        refreshCurrentSource(notify: false)
        // A delayed switch re-checks later: macOS may still restore another source right after app activation.
        if delayMs == 0 && currentSource?.id == id {
            return false
        }

        let generation = switchGeneration

        if delayMs > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs)) { [weak self] in
                self?.attemptSelect(id: id, remainingRetries: retryCount, generation: generation, recheckCurrent: true)
            }
        } else {
            attemptSelect(id: id, remainingRetries: retryCount, generation: generation, recheckCurrent: false)
        }
        return true
    }

    private func attemptSelect(
        id: String,
        remainingRetries: Int,
        generation: UInt64,
        recheckCurrent: Bool
    ) {
        guard switchGeneration == generation else { return }

        if recheckCurrent {
            // Re-check right before selecting so we never re-select an already-active IMKit source.
            refreshCurrentSource(notify: false)
            if currentSource?.id == id {
                pendingTargetID = nil
                return
            }
        }

        guard let target = findTISSource(id: id) else {
            pendingTargetID = nil
            return
        }

        pendingTargetID = id
        let status = TISSelectInputSource(target)

        // Third-party IMKit sources switch asynchronously across processes. Wait briefly before
        // verifying instead of reading synchronously and firing redundant TISSelectInputSource calls.
        let verifyDelayMs = status == noErr ? 120 : 80
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(verifyDelayMs)) { [weak self] in
            guard let self, self.switchGeneration == generation else { return }

            self.refreshCurrentSource(notify: true)
            guard self.currentSource?.id != id else { return }

            if remainingRetries > 0 {
                self.attemptSelect(
                    id: id,
                    remainingRetries: remainingRetries - 1,
                    generation: generation,
                    recheckCurrent: false
                )
            } else {
                self.pendingTargetID = nil
            }
        }
    }

    // MARK: - System Conflict Detection

    /// Checks whether macOS "Automatically switch to a document's input source" is enabled.
    func isPerDocumentInputSourceEnabled() -> Bool {
        guard let defaults = UserDefaults(suiteName: "com.apple.HIToolbox"),
              let props = defaults.dictionary(forKey: "AppleGlobalTextInputProperties"),
              let enabled = props["TextInputGlobalPropertyPerContextInput"] as? Bool else {
            return false
        }
        return enabled
    }

    // MARK: - Helpers

    private func startObservingSystemChanges() {
        let center = DistributedNotificationCenter.default()
        distributedObserver = center.addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshCurrentSource(notify: true)
            }
        }

        enabledListObserver = center.addObserver(
            forName: NSNotification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAvailableSources()
                self?.refreshCurrentSource(notify: true)
            }
        }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAvailableSources()
                self?.refreshCurrentSource(notify: false)
            }
        }
    }

    private func findTISSource(id: String) -> TISInputSource? {
        let filter: CFDictionary = [
            kTISPropertyInputSourceID as String: id
        ] as CFDictionary

        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
              let found = list.first else {
            return nil
        }
        return found
    }

    private func makeInfo(from source: TISInputSource) -> InputSourceInfo? {
        guard let idPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            return nil
        }
        let id = Unmanaged<CFString>.fromOpaque(idPtr).takeUnretainedValue() as String

        var bundleID: String?
        if let bundlePtr = TISGetInputSourceProperty(source, kTISPropertyBundleID) {
            bundleID = Unmanaged<CFString>.fromOpaque(bundlePtr).takeUnretainedValue() as String
        }

        let localizedName: String
        if let namePtr = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) {
            localizedName = Unmanaged<CFString>.fromOpaque(namePtr).takeUnretainedValue() as String
        } else {
            localizedName = id
        }

        var isASCII = false
        if let asciiPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsASCIICapable) {
            let cfBool = Unmanaged<CFBoolean>.fromOpaque(asciiPtr).takeUnretainedValue()
            isASCII = CFBooleanGetValue(cfBool)
        }

        var languages: [String] = []
        if let langsPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) {
            let cfArray = Unmanaged<CFArray>.fromOpaque(langsPtr).takeUnretainedValue()
            languages = (cfArray as? [String]) ?? []
        }

        var iconURL: URL?
        if let urlPtr = TISGetInputSourceProperty(source, kTISPropertyIconImageURL) {
            iconURL = Unmanaged<CFURL>.fromOpaque(urlPtr).takeUnretainedValue() as URL
        }

        let badge = InputSourceInfo.computeShortBadge(
            id: id,
            name: localizedName,
            isASCII: isASCII,
            languages: languages
        )

        return InputSourceInfo(
            id: id,
            bundleID: bundleID,
            localizedName: localizedName,
            shortBadge: badge,
            isASCII: isASCII,
            languages: languages,
            iconURL: iconURL
        )
    }

    private func cacheIconIfNeeded(for info: InputSourceInfo) {
        if iconCache[info.id] != nil { return }

        // 1. For third-party input methods (WeType, Squirrel/Rime, Sogou, Baidu, etc.),
        // prefer the official full-color AppIcon from their Input Methods bundle.
        if info.isThirdPartyInputMethod {
            if let appURL = resolveInputMethodBundleURL(bundleID: info.bundleID, sourceID: info.id) {
                let appIcon = NSWorkspace.shared.icon(forFile: appURL.path)
                appIcon.size = NSSize(width: 28, height: 28)
                iconCache[info.id] = appIcon
                return
            }
        }

        // 2. Fallback to TIS-provided icon image URL
        if let iconURL = info.iconURL, let image = NSImage(contentsOf: iconURL) {
            image.size = NSSize(width: 24, height: 24)
            iconCache[info.id] = image
        }
    }

    private func resolveInputMethodBundleURL(bundleID: String?, sourceID: String) -> URL? {
        if let bundleID, !bundleID.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return url
        }

        let searchDirs = [
            URL(fileURLWithPath: "/Library/Input Methods", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Input Methods", isDirectory: true)
        ]

        for dir in searchDirs {
            guard let items = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in items where item.pathExtension.lowercased() == "app" {
                guard let bundle = Bundle(url: item),
                      let bid = bundle.bundleIdentifier else { continue }
                if let bundleID, bid == bundleID {
                    return item
                }
                if sourceID.hasPrefix(bid) {
                    return item
                }
            }
        }
        return nil
    }
}
