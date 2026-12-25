import AppKit
import Carbon
import SwiftUI

/// Inline shortcut recorder pill with hover and recording state styling.
struct InlineShortcutRecorderCell: View {
    let language: AppLanguage
    let existingRule: ShortcutRule?
    let isRecording: Bool
    var isAvailable: Bool = true
    let message: String?
    let onToggleRecording: () -> Void
    let onClear: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            recordingControls

            if let message {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 162, alignment: .leading)
    }

    private var recordingControls: some View {
        HStack(spacing: 6) {
            Button(action: onToggleRecording) {
                HStack(spacing: 5) {
                    if isRecording {
                        Text(language.text("shortcuts.recording"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                    } else if let existingRule {
                        Text(existingRule.displayString)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.primary)
                    } else {
                        Text(language.text("shortcuts.record"))
                            .font(.system(size: 12))
                            .foregroundStyle(.primary.opacity(0.5))
                    }
                }
                .frame(width: 138, height: 25)
                .background(
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(isRecording ? AppTheme.systemBlue : (isHovered ? AppTheme.controlPillHoverFill : AppTheme.controlPillFill))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .strokeBorder(isRecording ? Color.clear : Color.primary.opacity(0.07), lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.10)) {
                    isHovered = hovering
                }
            }

            if existingRule != nil && !isRecording {
                Button {
                    onClear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary.opacity(0.75))
                }
                .buttonStyle(.plain)
                .help(language.text("shortcuts.clear"))
            } else {
                Spacer().frame(width: 15)
            }
        }
    }
}

/// Clean 3-column table (图标 | 输入法 | 快捷键).
struct InputSourceShortcutTable: View {
    private struct Replacement: Identifiable {
        let rule: ShortcutRule
        let conflicts: [ShortcutRule]
        var id: UUID { rule.id }
    }

    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager

    @State private var hoveredSourceID: String?
    @State private var recordingSourceID: String?
    @State private var keyMonitor: Any?
    @State private var messages: [String: String] = [:]
    @State private var replacement: Replacement?
    private var language: AppLanguage { coordinator.config.language }

    var body: some View {
        let unavailableIDs = coordinator.unavailableShortcutSourceIDs

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(language.text("common.icon"))
                    .frame(width: 66, alignment: .center)
                TableHeaderDivider()
                Text(language.text("common.inputSource"))
                    .frame(maxWidth: .infinity, alignment: .center)
                TableHeaderDivider()
                Text(language.text("shortcuts.title"))
                    .frame(width: 192, alignment: .center)
                TableHeaderDivider()
                Spacer().frame(width: 12)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.primary.opacity(0.82))
            .frame(height: 30)

            Rectangle()
                .fill(AppTheme.tableHeaderSeparator)
                .frame(height: 0.75)

            if inputSourceManager.availableSources.isEmpty && unavailableIDs.isEmpty {
                Text(language.text("shortcuts.empty"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(inputSourceManager.availableSources) { source in
                            shortcutSourceRow(source)
                        }
                        // Keep leftover shortcuts visible so they can be cleared.
                        ForEach(unavailableIDs, id: \.self) { id in
                            shortcutSourceRow(Self.placeholder(for: id), isAvailable: false)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .floatingPanelSurface(cornerRadius: 13)
        .onDisappear { stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            stopRecording()
        }
        .alert(item: $replacement) { replacement in
            let owners = replacement.conflicts.map { rule in
                inputSourceManager.info(for: rule.inputSourceID)?.localizedName ?? rule.inputSourceID
            }.joined(separator: "、")
            let target = inputSourceManager.info(for: replacement.rule.inputSourceID)?.localizedName
                ?? replacement.rule.inputSourceID
            return Alert(
                title: Text(language.text("shortcuts.replaceTitle")),
                message: Text(language.text("shortcuts.replaceMessage", replacement.rule.displayString, owners, target)),
                primaryButton: .destructive(Text(language.text("shortcuts.replace"))) {
                    assignShortcut(replacement.rule, replacing: replacement.conflicts)
                },
                secondaryButton: .cancel(Text(language.text("common.cancel")))
            )
        }
    }

    private static func placeholder(for id: String) -> InputSourceInfo {
        InputSourceInfo(
            id: id, bundleID: nil, localizedName: id, shortBadge: "?", isASCII: false, languages: [], iconURL: nil
        )
    }

    private func shortcutSourceRow(_ source: InputSourceInfo, isAvailable: Bool = true) -> some View {
        let rule = coordinator.shortcutRule(for: source.id)
        let isHovered = (hoveredSourceID == source.id)
        let isRecording = (recordingSourceID == source.id)
        let registrationFailed = isAvailable && !coordinator.config.isPaused
            && rule.map { !coordinator.hotKeyManager.isRegistered($0) } == true

        return HStack(spacing: 0) {
            Group {
                if source.isThirdPartyInputMethod, let icon = inputSourceManager.icon(for: source.id) {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else {
                    InputSourceBadgeChip(info: source, fallbackID: source.id)
                }
            }
            .frame(width: 66, alignment: .center)

            Text(source.localizedName)
                .font(.system(size: 13))
                .foregroundStyle(isAvailable ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, alignment: .leading)

            InlineShortcutRecorderCell(
                language: language,
                existingRule: rule,
                isRecording: isRecording,
                isAvailable: isAvailable,
                message: !isAvailable
                    ? language.text("rules.sourceUnavailable")
                    : messages[source.id] ?? (registrationFailed && !isRecording ? language.text("shortcuts.inactive") : nil),
                onToggleRecording: {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording(for: source.id)
                    }
                },
                onClear: {
                    messages.removeValue(forKey: source.id)
                    coordinator.clearShortcut(for: source.id)
                }
            )
            .frame(width: 192, alignment: .center)

            Spacer().frame(width: 12)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 34)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.045) : Color.clear)
                .padding(.horizontal, 6)
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.10)) {
                hoveredSourceID = hovering ? source.id : (hoveredSourceID == source.id ? nil : hoveredSourceID)
            }
        }
    }

    private func startRecording(for sourceID: String) {
        stopRecording()
        messages.removeValue(forKey: sourceID)
        recordingSourceID = sourceID
        // An existing binding can arrive as a Carbon event instead of a local key-down.
        coordinator.onRecordRegisteredShortcut = { rule in
            guard NSApp.isActive, recordingSourceID == sourceID else { return false }
            finishRecording(for: sourceID, keyCode: rule.keyCode, modifiers: rule.carbonModifiers)
            return true
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }
            finishRecording(
                for: sourceID,
                keyCode: UInt32(event.keyCode),
                modifiers: Self.carbonModifiers(from: event.modifierFlags)
            )
            return nil
        }
    }

    private func finishRecording(for sourceID: String, keyCode: UInt32, modifiers: UInt32) {
        guard (modifiers & UInt32(cmdKey | optionKey | controlKey)) != 0 else {
            messages[sourceID] = language.text("shortcuts.modifierRequired")
            return
        }
        stopRecording()
        assignShortcut(ShortcutRule(inputSourceID: sourceID, keyCode: keyCode, carbonModifiers: modifiers))
    }

    private func assignShortcut(_ rule: ShortcutRule, replacing confirmed: [ShortcutRule] = []) {
        messages.removeValue(forKey: rule.inputSourceID)
        switch coordinator.setShortcut(rule, replacing: confirmed) {
        case .saved:
            break
        case .conflict(let conflicts):
            replacement = Replacement(rule: rule, conflicts: conflicts)
        case .unavailable:
            messages[rule.inputSourceID] = language.text("shortcuts.unavailable", rule.displayString)
        }
    }

    private func stopRecording() {
        if let recordingSourceID {
            messages.removeValue(forKey: recordingSourceID)
        }
        recordingSourceID = nil
        coordinator.onRecordRegisteredShortcut = nil
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        return modifiers
    }
}

struct ShortcutsView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager
    private var language: AppLanguage { coordinator.config.language }

    var body: some View {
        VStack(spacing: 12) {
            InputSourceShortcutTable(
                coordinator: coordinator,
                inputSourceManager: inputSourceManager
            )

            HStack {
                Text(language.text("shortcuts.instructions"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.primary.opacity(0.65))
                Spacer()
                TactileButton(onBackdrop: true, cornerRadius: 6.5) {
                    inputSourceManager.refreshAvailableSources()
                } label: {
                    Text(language.text("shortcuts.refresh"))
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .frame(height: 25)
                }
            }
        }
    }
}
