import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case home, results, share, profile

    var title: String {
        switch self {
        case .home: "Home"
        case .results: "Results"
        case .share: "Share"
        case .profile: "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .results: "chart.bar"
        case .share: "square.and.arrow.up"
        case .profile: "person"
        }
    }
}

/// Signed-in shell: four tabs kept alive in a ZStack (state survives switching) under a custom bar.
struct MainTabView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedTab: AppTab = .home

    var body: some View {
        ZStack {
            tab(.home) { HomeView(selectedTab: $selectedTab) }
            tab(.results) { ResultsView() }
            tab(.share) { ShareView() }
            tab(.profile) { ProfileView() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BiaTabBar(selection: $selectedTab)
        }
        .biaScreen()
        .fullScreenCover(isPresented: reportReadyPresented) {
            ReportReadyView {
                selectedTab = .results
            }
        }
    }

    /// Shown until the research-sharing prompt has been answered once; dismissal is driven only by that decision.
    private var reportReadyPresented: Binding<Bool> {
        Binding(
            get: { store.report != nil && !store.researchConsent.decided },
            set: { _ in }
        )
    }

    private func tab<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = selectedTab == tab
        return content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
            .zIndex(isSelected ? 1 : 0)
    }
}

private struct BiaTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                item(tab)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Color.biaPaper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Color.biaInk).frame(height: 1.5)
        }
    }

    private func item(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 6) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(isSelected ? Color.biaInk : Color.biaMuted)
                    .frame(width: 46, height: 34)
                    .background(isSelected ? Color.biaGreen : Color.clear)
                    .overlay {
                        if isSelected {
                            Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5)
                        }
                    }
                MonoText(tab.title, size: 9, weight: .bold, color: isSelected ? .biaInk : .biaMuted)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .sensoryFeedback(.selection, trigger: isSelected) { _, new in new }
    }
}
