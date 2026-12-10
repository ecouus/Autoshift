import SwiftUI

enum RulesSubTab: String, CaseIterable, Identifiable {
    case byApp
    case byShortcut

    var id: String { rawValue }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .byApp: return language.text("rules.byApp")
        case .byShortcut: return language.text("rules.byShortcut")
        }
    }
}

struct UnifiedRulesView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager

    @State private var activeTab: RulesSubTab = .byApp

    var body: some View {
        VStack(spacing: 16) {
            AutoSwitchSegmentedBar(selection: $activeTab, title: { $0.title(in: coordinator.config.language) })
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
