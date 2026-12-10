import AppKit
import SwiftUI

private final class FloatingHUDPanel: NSPanel {
    var attachesToCameraHousing = false

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        attachesToCameraHousing ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }
}

private struct VisualEffectBlurView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

@MainActor
private final class FloatingIndicatorPresentation: ObservableObject {
    @Published var isVisible = false
}

private struct FloatingIndicatorWindowContent: View {
    @ObservedObject var presentation: FloatingIndicatorPresentation

    let style: FloatingIndicatorStyle
    let badge: String
    let fullName: String
    let isASCII: Bool
    let icon: NSImage?

    private var isCorner: Bool { style == .screenCorner }

    var body: some View {
        HStack(spacing: isCorner ? 9 : 6) {
            if isCorner {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 26, height: 26)
                        .clipShape(RoundedRectangle(cornerRadius: 6.5))
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isASCII ? AppTheme.accentGradient : AppTheme.warmGradient)
                            .frame(width: 26, height: 26)
                            .shadow(color: (isASCII ? Color.blue : Color.orange).opacity(0.28), radius: 4, x: 0, y: 2)

                        Text(badge)
                            .font(.system(size: badge.count >= 3 ? 9.5 : 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }

            Text(isCorner ? fullName : badge)
                .font(.system(size: isCorner ? 13.5 : 12, weight: .semibold, design: .rounded))
                .foregroundStyle(isCorner ? Color.primary : Color.white)
                .lineLimit(1)
                .frame(maxWidth: isCorner ? 200 : nil, alignment: .leading)
        }
        .padding(.leading, isCorner ? 7 : 10)
        .padding(.trailing, isCorner ? 14 : 10)
        .padding(.vertical, isCorner ? 6.5 : 0)
        .frame(minHeight: 22)
        .background {
            if isCorner {
                ZStack {
                    VisualEffectBlurView(material: .hudWindow, blendingMode: .behindWindow)
                    Color.white.opacity(0.12)
                }
            } else {
                Color(red: 0.12, green: 0.13, blue: 0.15)
            }
        }
        .clipShape(Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(isCorner ? 0.36 : 0.14), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.18), radius: 5, x: 0, y: 2)
        .opacity(presentation.isVisible ? 1 : 0)
        .animation(.easeOut(duration: presentation.isVisible ? 0.16 : 0.24), value: presentation.isVisible)
        .padding(isCorner ? 14 : 8)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fullName)
    }
}

/// Presents a transient input source indicator on the screen under the pointer.
@MainActor
final class FloatingIndicatorController {
    private let coordinator: AppCoordinator
    private let statusBar: StatusBarController
    private let presentation = FloatingIndicatorPresentation()
    private var panel: FloatingHUDPanel?
    private var hostingView: NSHostingView<FloatingIndicatorWindowContent>?
    private var lastRendered: (info: InputSourceInfo, style: FloatingIndicatorStyle)?
    private var hideTask: Task<Void, Never>?

    init(coordinator: AppCoordinator, statusBar: StatusBarController) {
        self.coordinator = coordinator
        self.statusBar = statusBar
    }

    deinit {
        hideTask?.cancel()
    }

    func show(for info: InputSourceInfo) {
        guard coordinator.config.showFloatingIndicator else {
            hide()
            return
        }
        let style = coordinator.config.floatingIndicatorStyle
        if style == .menuBar && statusBar.showInputSource(info) {
            hidePanel()
            return
        }
        statusBar.clearInputSource()
        present(info: info, style: style == .menuBar ? .screenCorner : style)
    }

    func previewNow() {
        guard let info = coordinator.inputSourceManager.currentSource else { return }
        show(for: info)
    }

    func hide() {
        statusBar.clearInputSource()
        hidePanel()
    }

    private func hidePanel() {
        hideTask?.cancel()
        hideTask = nil
        presentation.isVisible = false
        panel?.orderOut(nil)
    }

    private func present(info: InputSourceInfo, style: FloatingIndicatorStyle) {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }

        hideTask?.cancel()
        let panel = ensurePanel()
        render(info: info, style: style, in: panel)

        let rightArea = screen.auxiliaryTopRightArea
        let cameraHousing = style == .topCapsule && (rightArea?.width ?? 0) >= panel.frame.width
            ? Self.cameraHousingFrame(screenFrame: screen.frame, topInset: screen.safeAreaInsets.top,
                                      topLeftArea: screen.auxiliaryTopLeftArea, topRightArea: rightArea)
            : nil
        panel.attachesToCameraHousing = cameraHousing != nil
        panel.level = cameraHousing == nil ? .floating : .statusBar
        panel.setFrameOrigin(Self.panelOrigin(
            style: style, size: panel.frame.size, screenFrame: screen.frame,
            visibleFrame: screen.visibleFrame, safeTopInset: screen.safeAreaInsets.top, cameraHousing: cameraHousing
        ))
        panel.orderFrontRegardless()
        presentation.isVisible = true

        hideTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(1500))) != nil, let self else { return }
            self.presentation.isVisible = false
            guard (try? await Task.sleep(for: .milliseconds(240))) != nil else { return }
            self.panel?.orderOut(nil)
            self.hideTask = nil
        }
    }

    private func ensurePanel() -> FloatingHUDPanel {
        if let panel { return panel }
        let panel = FloatingHUDPanel(
            contentRect: NSRect(x: 0, y: 0, width: 170, height: 64),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.panel = panel
        return panel
    }

    private func render(info: InputSourceInfo, style: FloatingIndicatorStyle, in panel: FloatingHUDPanel) {
        if let lastRendered, lastRendered.info == info, lastRendered.style == style { return }

        let view = FloatingIndicatorWindowContent(
            presentation: presentation,
            style: style,
            badge: info.shortBadge,
            fullName: info.localizedName,
            isASCII: info.isASCII,
            icon: style == .screenCorner && info.isThirdPartyInputMethod
                ? coordinator.inputSourceManager.icon(for: info.id) : nil
        )

        let host: NSHostingView<FloatingIndicatorWindowContent>
        if let hostingView {
            host = hostingView
            host.rootView = view
        } else {
            host = NSHostingView(rootView: view)
            host.wantsLayer = true
            host.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = host
            hostingView = host
        }

        panel.setContentSize(host.fittingSize)
        lastRendered = (info, style)
    }

    nonisolated static func cameraHousingFrame(
        screenFrame: NSRect, topInset: CGFloat, topLeftArea: NSRect?, topRightArea: NSRect?
    ) -> NSRect? {
        guard topInset > 0, let left = topLeftArea, let right = topRightArea,
              !left.isEmpty, !right.isEmpty, left.maxX < right.minX else { return nil }
        return NSRect(x: left.maxX, y: screenFrame.maxY - topInset,
                      width: right.minX - left.maxX, height: topInset)
    }

    nonisolated static func panelOrigin(
        style: FloatingIndicatorStyle,
        size: NSSize,
        screenFrame: NSRect,
        visibleFrame: NSRect,
        safeTopInset: CGFloat,
        cameraHousing: NSRect? = nil
    ) -> NSPoint {
        if style == .topCapsule, let cameraHousing {
            return NSPoint(x: cameraHousing.maxX, y: cameraHousing.midY - size.height / 2)
        }
        let top = min(visibleFrame.maxY, screenFrame.maxY - safeTopInset)
        let inset: CGFloat = style == .screenCorner ? 14 : 0
        let rightmostX = visibleFrame.maxX - size.width - inset
        let preferredX = style == .screenCorner ? rightmostX : screenFrame.midX - size.width / 2
        return NSPoint(
            x: max(visibleFrame.minX, min(preferredX, rightmostX)),
            y: max(visibleFrame.minY, top - size.height - inset)
        )
    }
}
