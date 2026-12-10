import AppKit
import SwiftUI

enum PreferencesSection: String, CaseIterable, Identifiable {
    case rules
    case settings

    var id: String { rawValue }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .rules: return language.text("nav.rules")
        case .settings: return language.text("nav.general")
        }
    }

    var systemImage: String {
        switch self {
        case .rules: return "cube.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .rules: return Color(red: 0.96, green: 0.24, blue: 0.22)
        case .settings: return Color(red: 0.05, green: 0.53, blue: 0.99)
        }
    }
}

struct PreferencesRootView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager
    var onPreviewFloating: () -> Void

    @State private var selectedSection: PreferencesSection = .rules
    @State private var hoveredSection: PreferencesSection?
    @State private var isStatusHovered: Bool = false
    private var language: AppLanguage { coordinator.config.language }

    var body: some View {
        ZStack {
            AppTheme.windowBackdrop
                .ignoresSafeArea()

            HStack(spacing: 0) {
                floatingSidebar
                    .frame(width: 186)
                    .floatingPanelSurface(cornerRadius: 15)
                    .padding(.leading, 10)
                    .padding(.vertical, 10)

                Group {
                    switch selectedSection {
                    case .rules:
                        UnifiedRulesView(
                            coordinator: coordinator,
                            inputSourceManager: inputSourceManager
                        )
                    case .settings:
                        AppearanceSettingsView(
                            coordinator: coordinator,
                            onPreviewFloating: onPreviewFloating
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 720, minHeight: 480)
    }

    private var floatingSidebar: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 46)

            VStack(spacing: 8) {
                AutoshiftBrandIcon(size: 54)

                VStack(spacing: 3) {
                    Text(language.text("nav.title"))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text("Autoshift \(AppCoordinator.appVersion)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)

                // Status pill with glowing dot (click to toggle pause/resume)
                statusPillButton
                    .padding(.top, 4)
            }
            .padding(.bottom, 24)

            VStack(spacing: 5) {
                ForEach(PreferencesSection.allCases) { section in
                    sidebarItem(section)
                }
            }
            .padding(.horizontal, 12)

            Spacer()

            if coordinator.perDocumentInputSourceEnabled {
                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        selectedSection = .settings
                    }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                        Text(language.text("nav.conflict"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.orange.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 18)
            }
        }
    }

    private var statusPillButton: some View {
        let isPaused = coordinator.config.isPaused
        let dotColor: Color = isPaused ? .orange : Color(red: 0.14, green: 0.78, blue: 0.44)

        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                coordinator.togglePaused()
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                    .shadow(color: dotColor.opacity(0.65), radius: 3)

                Text(isPaused ? language.text("nav.paused") : language.text("nav.running"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.88))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 4.5)
            .background(
                Capsule(style: .continuous)
                    .fill(dotColor.opacity(isStatusHovered ? 0.20 : 0.12))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(dotColor.opacity(isStatusHovered ? 0.40 : 0.24), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .help(isPaused ? language.text("nav.resumeHelp") : language.text("nav.pauseHelp"))
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isStatusHovered = hovering
            }
        }
    }

    private func sidebarItem(_ section: PreferencesSection) -> some View {
        let isSelected = (selectedSection == section)
        let isHovered = (hoveredSection == section)

        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                selectedSection = section
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(section.badgeColor)
                        .frame(width: 22, height: 22)
                    Image(systemName: section.systemImage)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                }

                Text(section.title(in: language))
                    .font(.system(size: 13.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? .white : .primary)

                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.systemBlue)
                        .shadow(color: AppTheme.systemBlue.opacity(0.24), radius: 4, x: 0, y: 1.5)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                hoveredSection = hovering ? section : (hoveredSection == section ? nil : hoveredSection)
            }
        }
    }
}

@MainActor
final class PreferencesWindowController: NSObject, NSWindowDelegate {
    private let coordinator: AppCoordinator
    private let onPreviewFloating: () -> Void
    private var window: NSWindow?

    init(coordinator: AppCoordinator, onPreviewFloating: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onPreviewFloating = onPreviewFloating
        super.init()
    }

    func showWindow() {
        NSApp.setActivationPolicy(.regular)
        coordinator.refreshPreferencesData()

        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let rootView = PreferencesRootView(
            coordinator: coordinator,
            inputSourceManager: coordinator.inputSourceManager,
            onPreviewFloating: onPreviewFloating
        )
        let hostingController = NSHostingController(rootView: rootView)

        let window = NSWindow(contentViewController: hostingController)
        window.title = coordinator.config.language.text("nav.title")
        window.setContentSize(NSSize(width: 740, height: 500))
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self

        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func updateTitle() {
        window?.title = coordinator.config.language.text("nav.title")
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Release the SwiftUI view hierarchy and backing window buffers when closed to minimize idle RAM
        window?.contentViewController = nil
        window?.delegate = nil
        window = nil
    }
}
