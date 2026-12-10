import AppKit
import SwiftUI

struct AppearanceSettingsView: View {
    @ObservedObject var coordinator: AppCoordinator
    var onPreviewFloating: () -> Void

    @State private var statusBanner: String?
    @State private var showResetConfirm: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Card 1: 启动与显示
                SettingsCard(
                    title: "启动与显示",
                    icon: "display",
                    iconColor: AppTheme.systemBlue
                ) {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 28) {
                            checkboxRow("登录时启动", isOn: Binding(
                                get: { coordinator.config.launchAtLogin },
                                set: { coordinator.setLaunchAtLogin($0) }
                            ))

                            checkboxRow("隐藏菜单栏图标", isOn: Binding(
                                get: { coordinator.config.hideMenuBarIcon },
                                set: { newVal in
                                    coordinator.config.hideMenuBarIcon = newVal
                                    coordinator.saveConfig()
                                }
                            ))

                            Spacer()
                        }

                        Divider().opacity(0.6)

                        checkboxRow("切换时提示输入法", isOn: Binding(
                            get: { coordinator.config.showFloatingIndicator },
                            set: { newVal in
                                coordinator.config.showFloatingIndicator = newVal
                                coordinator.saveConfig()
                            }
                        ))

                        if coordinator.config.showFloatingIndicator {
                            HStack(spacing: 12) {
                                Text("提示样式")
                                    .font(.system(size: 13))
                                    .fixedSize()
                                    .accessibilityHidden(true)

                                Picker("提示样式", selection: Binding(
                                    get: { coordinator.config.floatingIndicatorStyle },
                                    set: { style in
                                        coordinator.config.floatingIndicatorStyle = style
                                        coordinator.saveConfig()
                                    }
                                )) {
                                    Text("右上角浮窗").tag(FloatingIndicatorStyle.screenCorner)
                                    Text("刘海旁提示").tag(FloatingIndicatorStyle.topCapsule)
                                    Text("菜单栏提示").tag(FloatingIndicatorStyle.menuBar)
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .frame(width: 260)

                                Spacer()

                                pillButton("预览") {
                                    onPreviewFloating()
                                }
                            }
                            .padding(.leading, 24)

                            if coordinator.config.floatingIndicatorStyle == .menuBar && coordinator.config.hideMenuBarIcon {
                                Text("菜单栏图标已隐藏，提示会显示在右上角。")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 24)
                            }
                        }
                    }
                }

                // Card 2: 系统状态
                SettingsCard(
                    title: "系统状态",
                    icon: "checkmark.shield.fill",
                    iconColor: coordinator.perDocumentInputSourceEnabled ? .orange : .green
                ) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("系统「自动切换到文稿的输入法」")
                                .font(.system(size: 13, weight: .medium))
                            Text(coordinator.perDocumentInputSourceEnabled
                                 ? "检测到已开启，可能覆盖自动切换，请在「键盘 > 输入法 > 编辑」中关闭"
                                 : "未开启冲突项，系统环境正常")
                                .font(.system(size: 11.5))
                                .foregroundStyle(coordinator.perDocumentInputSourceEnabled ? .orange : .secondary)
                        }
                        Spacer()
                        pillButton("键盘设置") {
                            openKeyboardSettings()
                        }
                    }
                }

                // Card 3: 规则备份
                SettingsCard(
                    title: "规则备份",
                    icon: "arrow.up.arrow.down",
                    iconColor: Color(red: 0.69, green: 0.36, blue: 0.96)
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 9) {
                            pillButton("导入规则") {
                                if let msg = coordinator.importRulesWithPanel() {
                                    statusBanner = msg
                                }
                            }
                            pillButton("导出规则") {
                                if let msg = coordinator.exportRulesWithPanel() {
                                    statusBanner = msg
                                }
                            }
                            pillButton("查看配置") {
                                NSWorkspace.shared.activateFileViewerSelecting([coordinator.configStore.configURL])
                            }

                            Spacer()

                            TactileButton(isDestructive: true, cornerRadius: 6.5) {
                                showResetConfirm = true
                            } label: {
                                Text("重置规则")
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
        .alert("重置所有设置与规则", isPresented: $showResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认重置", role: .destructive) {
                coordinator.resetAllConfig()
                statusBanner = "所有设置与规则已重置。"
            }
        } message: {
            Text("此操作会清空所有程序规则与快捷键设置，建议先导出备份。")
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
