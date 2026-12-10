import AppKit
import SwiftUI

struct AppearanceSettingsView: View {
    @ObservedObject var coordinator: AppCoordinator
    var onPreviewFloating: () -> Void

    @State private var statusBanner: String?
    @State private var showResetConfirm: Bool = false
    private var language: AppLanguage { coordinator.config.language }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                SettingsCard(
                    title: language.text("settings.startupDisplay"),
                    icon: "display",
                    iconColor: AppTheme.systemBlue
                ) {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 28) {
                            checkboxRow(language.text("settings.launchAtLogin"), isOn: Binding(
                                get: { coordinator.config.launchAtLogin },
                                set: { coordinator.setLaunchAtLogin($0) }
                            ))

                            checkboxRow(language.text("settings.hideMenuBarIcon"), isOn: Binding(
                                get: { coordinator.config.hideMenuBarIcon },
                                set: { newVal in
                                    coordinator.config.hideMenuBarIcon = newVal
                                    coordinator.saveConfig()
                                }
                            ))

                            Spacer()
                        }

                        Divider().opacity(0.6)

                        HStack(spacing: 12) {
                            Text(language.text("settings.language"))
                                .font(.system(size: 13))
                                .accessibilityHidden(true)

                            Spacer()

                            Picker(language.text("settings.language"), selection: Binding(
                                get: { coordinator.config.language },
                                set: { language in
                                    statusBanner = nil
                                    coordinator.config.language = language
                                    coordinator.saveConfig()
                                }
                            )) {
                                ForEach(AppLanguage.allCases, id: \.self) { language in
                                    Text(language.displayName).tag(language)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 160)
                        }

                        Divider().opacity(0.6)

                        checkboxRow(language.text("settings.showInputHint"), isOn: Binding(
                            get: { coordinator.config.showFloatingIndicator },
                            set: { newVal in
                                coordinator.config.showFloatingIndicator = newVal
                                coordinator.saveConfig()
                            }
                        ))

                        if coordinator.config.showFloatingIndicator {
                            HStack(spacing: 12) {
                                Text(language.text("settings.hintStyle"))
                                    .font(.system(size: 13))
                                    .fixedSize()
                                    .accessibilityHidden(true)

                                Picker(language.text("settings.hintStyle"), selection: Binding(
                                    get: { coordinator.config.floatingIndicatorStyle },
                                    set: { style in
                                        coordinator.config.floatingIndicatorStyle = style
                                        coordinator.saveConfig()
                                    }
                                )) {
                                    Text(language.text("settings.hintCorner")).tag(FloatingIndicatorStyle.screenCorner)
                                    Text(language.text("settings.hintNotch")).tag(FloatingIndicatorStyle.topCapsule)
                                    Text(language.text("settings.hintMenuBar")).tag(FloatingIndicatorStyle.menuBar)
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .frame(width: 260)

                                Spacer()

                                pillButton(language.text("settings.preview")) {
                                    onPreviewFloating()
                                }
                            }
                            .padding(.leading, 24)

                            if coordinator.config.floatingIndicatorStyle == .menuBar && coordinator.config.hideMenuBarIcon {
                                Text(language.text("settings.hiddenMenuBarFallback"))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 24)
                            }
                        }
                    }
                }

                SettingsCard(
                    title: language.text("settings.systemStatus"),
                    icon: "checkmark.shield.fill",
                    iconColor: coordinator.perDocumentInputSourceEnabled ? .orange : .green
                ) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(language.text("settings.documentInput"))
                                .font(.system(size: 13, weight: .medium))
                            Text(coordinator.perDocumentInputSourceEnabled
                                 ? language.text("settings.documentInputWarning")
                                 : language.text("settings.documentInputOK"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(coordinator.perDocumentInputSourceEnabled ? .orange : .secondary)
                        }
                        Spacer()
                        pillButton(language.text("settings.keyboard")) {
                            openKeyboardSettings()
                        }
                    }
                }

                SettingsCard(
                    title: language.text("settings.ruleBackup"),
                    icon: "arrow.up.arrow.down",
                    iconColor: Color(red: 0.69, green: 0.36, blue: 0.96)
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 9) {
                            pillButton(language.text("settings.importRules")) {
                                if let msg = coordinator.importRulesWithPanel() {
                                    statusBanner = msg
                                }
                            }
                            pillButton(language.text("settings.exportRules")) {
                                if let msg = coordinator.exportRulesWithPanel() {
                                    statusBanner = msg
                                }
                            }
                            pillButton(language.text("settings.showConfig")) {
                                NSWorkspace.shared.activateFileViewerSelecting([coordinator.configStore.configURL])
                            }

                            Spacer()

                            TactileButton(isDestructive: true, cornerRadius: 6.5) {
                                showResetConfirm = true
                            } label: {
                                Text(language.text("settings.reset"))
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 12)
                                    .frame(height: 26)
                            }
                        }

                        if let statusBanner {
                            Text(statusBanner)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .onAppear {
            coordinator.refreshSystemStatus()
        }
        .alert(language.text("settings.resetTitle"), isPresented: $showResetConfirm) {
            Button(language.text("common.cancel"), role: .cancel) {}
            Button(language.text("settings.resetConfirm"), role: .destructive) {
                coordinator.resetAllConfig()
                statusBanner = language.text("settings.resetDone")
            }
        } message: {
            Text(language.text("settings.resetMessage"))
        }
    }

    private func openKeyboardSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"),
              !NSWorkspace.shared.open(url),
              let fallback = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard") else { return }
        NSWorkspace.shared.open(fallback)
    }

    private func checkboxRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            CleanRoundedCheckbox(isOn: isOn)
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.primary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            isOn.wrappedValue.toggle()
        }
    }

    private func pillButton(_ title: String, action: @escaping () -> Void) -> some View {
        TactileButton(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .frame(height: 26)
        }
    }
}
