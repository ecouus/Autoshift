import SwiftUI

enum RulesSubTab: String, CaseIterable, Identifiable {
    case byApp
    case byShortcut

    var id: String { rawValue }

    var title: String {
        switch self {
        case .byApp: return "按程序切换"
        case .byShortcut: return "按快捷键切换"
        }
    }
}

struct UnifiedRulesView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager

    @State private var activeTab: RulesSubTab = .byApp

    var body: some View {
        VStack(spacing: 16) {
            AutoSwitchSegmentedBar(selection: $activeTab, title: \.title)
                .padding(.top, 20)

            Group {
                switch activeTab {
                case .byApp:
                    AppRulesView(
                        coordinator: coordinator,
                        inputSourceManager: inputSourceManager
                    )
                case .byShortcut:
                    ShortcutsView(
                        coordinator: coordinator,
                        inputSourceManager: inputSourceManager
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }
}
