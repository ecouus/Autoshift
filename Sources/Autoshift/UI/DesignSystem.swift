import AppKit
import SwiftUI

enum AppTheme {
    /// Adaptive colors matching dual floating-panel macOS aesthetics
    static let windowBackdrop = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1.0)
            : NSColor(calibratedRed: 0.77, green: 0.77, blue: 0.79, alpha: 1.0)
    })

    static let floatingPanelFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.165, green: 0.165, blue: 0.185, alpha: 1.0)
            : NSColor(calibratedRed: 0.895, green: 0.895, blue: 0.905, alpha: 1.0)
    })

    static let floatingPanelBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.09)
            : NSColor.white.withAlphaComponent(0.55)
    })

    static let controlPillFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.25, green: 0.25, blue: 0.27, alpha: 1.0)
            : NSColor(calibratedRed: 0.79, green: 0.79, blue: 0.80, alpha: 1.0)
    })

    static let controlPillHoverFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.30, green: 0.30, blue: 0.33, alpha: 1.0)
            : NSColor(calibratedRed: 0.73, green: 0.73, blue: 0.75, alpha: 1.0)
    })

    static let backdropControlFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.21, green: 0.21, blue: 0.23, alpha: 1.0)
            : NSColor(calibratedRed: 0.68, green: 0.68, blue: 0.70, alpha: 1.0)
    })

    static let backdropControlHoverFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.27, green: 0.27, blue: 0.30, alpha: 1.0)
            : NSColor(calibratedRed: 0.62, green: 0.62, blue: 0.65, alpha: 1.0)
    })

    static let tableHeaderSeparator = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.10)
            : NSColor.black.withAlphaComponent(0.11)
    })

    static let systemBlue = Color(red: 0.0, green: 0.48, blue: 1.0)

    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.0, green: 0.48, blue: 1.0),
            Color(red: 0.04, green: 0.52, blue: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let warmGradient = LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.68, blue: 0.18),
            Color(red: 0.98, green: 0.47, blue: 0.08)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Applies refined macOS floating panel depth (subtle specular border + soft ambient shadow).
struct FloatingPanelSurface: ViewModifier {
    var cornerRadius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.floatingPanelFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(AppTheme.floatingPanelBorder, lineWidth: 0.85)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 2)
    }
}

extension View {
    func floatingPanelSurface(cornerRadius: CGFloat = 14) -> some View {
        modifier(FloatingPanelSurface(cornerRadius: cornerRadius))
    }
}

/// Tactile button with smooth hover highlight for both card interiors and window backdrop toolbars.
struct TactileButton<Label: View>: View {
    var onBackdrop: Bool = false
    var isDestructive: Bool = false
    var isDisabled: Bool = false
    var cornerRadius: CGFloat = 6.5
    var action: () -> Void
    @ViewBuilder var label: () -> Label

    @State private var isHovered: Bool = false

    private var fillColor: Color {
        if isDestructive {
            return isHovered ? Color.red.opacity(0.18) : Color.red.opacity(0.10)
        }
        if onBackdrop {
            return isHovered ? AppTheme.backdropControlHoverFill : AppTheme.backdropControlFill
        }
        return isHovered ? AppTheme.controlPillHoverFill : AppTheme.controlPillFill
    }

    var body: some View {
        Button(action: action) {
            label()
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(fillColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            isDestructive ? Color.clear : Color.primary.opacity(onBackdrop ? 0.10 : 0.06),
                            lineWidth: 0.75
                        )
                )
                .opacity(isDisabled ? 0.45 : 1.0)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovering && !isDisabled
            }
        }
    }
}

/// Clean card matching AutoSwitchInput's rounded floating panel surface.
struct SettingsCard<Content: View>: View {
    var title: String
    var icon: String
    var iconColor: Color = AppTheme.systemBlue
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(iconColor)
                        .frame(width: 22, height: 22)
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
            }

            content()
        }
        .padding(14)
        .floatingPanelSurface(cornerRadius: 13)
    }
}

/// Shared vertical separator for table column headers.
struct TableHeaderDivider: View {
    var body: some View {
        Rectangle()
            .fill(AppTheme.tableHeaderSeparator)
            .frame(width: 0.75, height: 14)
    }
}

/// Top segmented switcher with smooth spring sliding indicator (matchedGeometryEffect).
struct AutoSwitchSegmentedBar<SelectionValue: Hashable & CaseIterable & Identifiable>: View where SelectionValue.AllCases: RandomAccessCollection {
    @Binding var selection: SelectionValue
    let title: (SelectionValue) -> String

    @Namespace private var sliderNamespace

    var body: some View {
        let items = Array(SelectionValue.allCases)
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isSelected = (selection == item)
                let nextIsSelected = (index + 1 < items.count) && (selection == items[index + 1])

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 14)
                        .frame(height: 26)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(AppTheme.systemBlue)
                                    .shadow(color: AppTheme.systemBlue.opacity(0.28), radius: 3, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "segmentSlider", in: sliderNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if index < items.count - 1 {
                    Rectangle()
                        .fill(isSelected || nextIsSelected ? Color.clear : AppTheme.tableHeaderSeparator)
                        .frame(width: 1, height: 14)
                }
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(AppTheme.backdropControlFill.opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
        )
    }
}

// MARK: - Input Source Small Badge Icon Factory (for Dropdown & Menu)

@MainActor
private enum DropdownBadgeIconFactory {
    private static var cache: [String: NSImage] = [:]

    static func smallIcon(for source: InputSourceInfo, manager: InputSourceManager) -> NSImage {
        if let cached = cache[source.id] {
            return cached
        }

        let targetSize = NSSize(width: 15, height: 15)

        if source.isThirdPartyInputMethod, let rawIcon = manager.icon(for: source.id) {
            let rendered = NSImage(size: targetSize, flipped: false) { rect in
                let path = NSBezierPath(roundedRect: rect, xRadius: 3.5, yRadius: 3.5)
                path.addClip()
                rawIcon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                return true
            }
            cache[source.id] = rendered
            return rendered
        }

        // Crisp mini colored badge for system input sources (ABC / 拼 / etc.)
        let badgeText = source.shortBadge.count > 2 ? String(source.shortBadge.prefix(1)) : source.shortBadge
        let rendered = NSImage(size: targetSize, flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: 3.5, yRadius: 3.5)
            path.addClip()
            let gradient = source.isASCII
                ? NSGradient(colors: [
                    NSColor(calibratedRed: 0.08, green: 0.48, blue: 0.99, alpha: 1.0),
                    NSColor(calibratedRed: 0.22, green: 0.68, blue: 1.0, alpha: 1.0)
                ])
                : NSGradient(colors: [
                    NSColor(calibratedRed: 0.96, green: 0.44, blue: 0.22, alpha: 1.0),
                    NSColor(calibratedRed: 0.99, green: 0.62, blue: 0.26, alpha: 1.0)
                ])
            gradient?.draw(in: rect, angle: -45)

            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let fontSize: CGFloat = badgeText.count >= 2 ? 7.5 : 9.5
            let str = NSAttributedString(string: badgeText, attributes: [
                .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: NSColor.white,
                .paragraphStyle: para
            ])
            let strSize = str.size()
            str.draw(in: NSRect(
                x: rect.minX,
                y: rect.midY - strSize.height * 0.51,
                width: rect.width,
                height: strSize.height
            ))
            return true
        }
        cache[source.id] = rendered
        return rendered
    }
}

/// Exact gray pill dropdown with native NSMenu popup and crisp mini input source icons.
struct CleanInputSourceDropdown: View {
    @ObservedObject var inputSourceManager: InputSourceManager
    @Binding var selection: String
    let emptyLabel: String
    var width: CGFloat = 148
    var onBackdrop: Bool = false

    private var selectedInfo: InputSourceInfo? {
        selection.isEmpty ? nil : inputSourceManager.info(for: selection)
    }

    private var selectedDisplayName: String {
        if selection.isEmpty { return emptyLabel }
        return selectedInfo?.localizedName ?? selection
    }

    private var selectedIcon: NSImage? {
        guard let info = selectedInfo else { return nil }
        return DropdownBadgeIconFactory.smallIcon(for: info, manager: inputSourceManager)
    }

    var body: some View {
        NativeDropdownTrigger(
            title: selectedDisplayName,
            selectedIcon: selectedIcon,
            width: width,
            onBackdrop: onBackdrop,
            makeItems: makeMenuItems,
            selectedID: selection,
            onSelect: { newID in
                selection = newID
            }
        )
        .frame(width: width, height: 26)
    }

    private func makeMenuItems() -> [NativeDropdownTrigger.MenuItem] {
        var list: [NativeDropdownTrigger.MenuItem] = [("", emptyLabel, nil)]
        for source in inputSourceManager.availableSources {
            let icon = DropdownBadgeIconFactory.smallIcon(for: source, manager: inputSourceManager)
            list.append((source.id, source.localizedName, icon))
        }
        return list
    }
}

private struct NativeDropdownTrigger: NSViewRepresentable {
    typealias MenuItem = (id: String, title: String, icon: NSImage?)

    let title: String
    let selectedIcon: NSImage?
    let width: CGFloat
    let onBackdrop: Bool
    let makeItems: () -> [MenuItem]
    let selectedID: String
    let onSelect: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect)
    }

    func makeNSView(context: Context) -> DropdownHostButton {
        let btn = DropdownHostButton(frame: NSRect(x: 0, y: 0, width: width, height: 26), onBackdrop: onBackdrop)
        btn.onClick = { [weak btn, coordinator = context.coordinator] in
            guard let btn else { return }
            coordinator.showMenu(from: btn)
        }
        context.coordinator.makeItems = makeItems
        context.coordinator.selectedID = selectedID
        btn.update(title: title, icon: selectedIcon)
        return btn
    }

    func updateNSView(_ nsView: DropdownHostButton, context: Context) {
        context.coordinator.makeItems = makeItems
        context.coordinator.selectedID = selectedID
        context.coordinator.onSelect = onSelect
        nsView.onBackdrop = onBackdrop
        nsView.update(title: title, icon: selectedIcon)
    }

    final class Coordinator: NSObject {
        var makeItems: () -> [MenuItem] = { [] }
        var selectedID: String = ""
        var onSelect: (String) -> Void

        init(onSelect: @escaping (String) -> Void) {
            self.onSelect = onSelect
        }

        func showMenu(from view: NSView) {
            let menu = NSMenu()
            menu.minimumWidth = view.bounds.width
            for (index, item) in makeItems().enumerated() {
                if index == 1 {
                    menu.addItem(.separator())
                }
                let menuItem = NSMenuItem(title: item.title, action: #selector(handleSelect(_:)), keyEquivalent: "")
                menuItem.target = self
                menuItem.representedObject = item.id
                menuItem.image = item.icon
                menuItem.state = (item.id == selectedID) ? .on : .off
                menu.addItem(menuItem)
            }
            menu.popUp(positioning: menu.items.first(where: { $0.state == .on }), at: NSPoint(x: 0, y: view.bounds.height + 2), in: view)
        }

        @objc private func handleSelect(_ sender: NSMenuItem) {
            if let id = sender.representedObject as? String {
                onSelect(id)
            }
        }
    }
}

private final class DropdownHostButton: NSView {
    var onClick: (() -> Void)?
    var onBackdrop: Bool {
        didSet {
            if oldValue != onBackdrop {
                updateAppearance()
            }
        }
    }

    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "-")
    private let chevronView = NSImageView()
    private var titleLeadingWithIcon: NSLayoutConstraint!
    private var titleLeadingWithoutIcon: NSLayoutConstraint!
    private var isHovered = false
    private var trackingAreaRef: NSTrackingArea?

    init(frame frameRect: NSRect, onBackdrop: Bool = false) {
        self.onBackdrop = onBackdrop
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6.5
        layer?.borderWidth = 0.75
        layer?.masksToBounds = true

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.isHidden = true

        titleLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
        chevronView.image = NSImage(systemSymbolName: "chevron.up.chevron.down", accessibilityDescription: nil)?
            .withSymbolConfiguration(symbolConfig)
        chevronView.contentTintColor = .labelColor.withAlphaComponent(0.75)
        chevronView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(chevronView)

        titleLeadingWithIcon = titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6)
        titleLeadingWithoutIcon = titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 15),
            iconView.heightAnchor.constraint(equalToConstant: 15),

            titleLeadingWithoutIcon,
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -6),

            chevronView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -9),
            chevronView.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 12),
            chevronView.heightAnchor.constraint(equalToConstant: 14)
        ])

        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(title: String, icon: NSImage?) {
        titleLabel.stringValue = title
        toolTip = title
        iconView.image = icon
        let hasIcon = (icon != nil)
        iconView.isHidden = !hasIcon
        titleLeadingWithIcon.isActive = hasIcon
        titleLeadingWithoutIcon.isActive = !hasIcon
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let baseColor: NSColor
        let borderColor: NSColor
        if isDark {
            if onBackdrop {
                baseColor = isHovered
                    ? NSColor(calibratedRed: 0.27, green: 0.27, blue: 0.30, alpha: 1.0)
                    : NSColor(calibratedRed: 0.21, green: 0.21, blue: 0.23, alpha: 1.0)
            } else {
                baseColor = isHovered
                    ? NSColor(calibratedRed: 0.30, green: 0.30, blue: 0.33, alpha: 1.0)
                    : NSColor(calibratedRed: 0.25, green: 0.25, blue: 0.27, alpha: 1.0)
            }
            borderColor = NSColor.white.withAlphaComponent(0.10)
        } else {
            if onBackdrop {
                baseColor = isHovered
                    ? NSColor(calibratedRed: 0.62, green: 0.62, blue: 0.65, alpha: 1.0)
                    : NSColor(calibratedRed: 0.68, green: 0.68, blue: 0.70, alpha: 1.0)
                borderColor = NSColor.black.withAlphaComponent(0.10)
            } else {
                baseColor = isHovered
                    ? NSColor(calibratedRed: 0.74, green: 0.74, blue: 0.76, alpha: 1.0)
                    : NSColor(calibratedRed: 0.80, green: 0.80, blue: 0.81, alpha: 1.0)
                borderColor = NSColor.black.withAlphaComponent(0.07)
            }
        }
        layer?.backgroundColor = baseColor.cgColor
        layer?.borderColor = borderColor.cgColor
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingAreaRef {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        updateAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        updateAppearance()
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }
}

/// Clean rounded square checkbox with subtle hover feedback.
struct CleanRoundedCheckbox: View {
    @Binding var isOn: Bool
    @State private var isHovered: Bool = false

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.12)) {
                isOn.toggle()
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(isOn ? AppTheme.systemBlue : (isHovered ? AppTheme.controlPillHoverFill : AppTheme.controlPillFill))
                    .frame(width: 17, height: 17)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .strokeBorder(isOn ? Color.clear : Color.primary.opacity(0.08), lineWidth: 0.75)
                    )

                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.10)) {
                isHovered = hovering
            }
        }
    }
}

/// Displays a colored mini-badge for an input source.
struct InputSourceBadgeChip: View {
    let info: InputSourceInfo?
    let fallbackID: String

    var body: some View {
        let isASCII = info?.isASCII ?? fallbackID.lowercased().contains("abc")
        let badge = info?.shortBadge ?? "IM"
        Text(badge)
            .font(.system(size: badge.count >= 3 ? 9 : 11, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 24, height: 22)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isASCII ? AppTheme.accentGradient : AppTheme.warmGradient)
            )
    }
}

/// Original Autoshift brand icon: sleek 3D keycap with Shift (⇧) glyph and green LED indicator.
struct AutoshiftBrandIcon: View {
    var size: CGFloat = 58

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.13, green: 0.22, blue: 0.44),
                            Color(red: 0.08, green: 0.38, blue: 0.86),
                            Color(red: 0.06, green: 0.62, blue: 0.90)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: Color.blue.opacity(0.28), radius: 5, x: 0, y: 2)

            let baseW = size * 0.68
            let baseH = size * 0.64
            RoundedRectangle(cornerRadius: baseW * 0.22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.80, green: 0.86, blue: 0.94),
                            Color(red: 0.64, green: 0.72, blue: 0.84)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: baseW, height: baseH)
                .offset(y: size * 0.015)
                .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 2)

            let topW = baseW * 0.88
            let topH = baseH * 0.84
            ZStack {
                RoundedRectangle(cornerRadius: topW * 0.19, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white, Color(red: 0.93, green: 0.96, blue: 1.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: topW * 0.19, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                    )

                Circle()
                    .fill(Color(red: 0.12, green: 0.82, blue: 0.52))
                    .frame(width: topW * 0.12, height: topW * 0.12)
                    .shadow(color: Color(red: 0.10, green: 0.84, blue: 0.54).opacity(0.75), radius: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(topW * 0.13)

                Image(systemName: "shift")
                    .font(.system(size: topW * 0.44, weight: .bold))
                    .foregroundStyle(Color(red: 0.08, green: 0.42, blue: 0.94))
                    .offset(y: topH * 0.02)
            }
            .frame(width: topW, height: topH)
            .offset(y: -size * 0.015)
        }
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
        )
    }
}
