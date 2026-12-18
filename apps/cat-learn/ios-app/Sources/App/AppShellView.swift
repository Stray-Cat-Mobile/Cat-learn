// Port of src/App.tsx and src/components/AppShell.tsx
// Evidence: apps/Cat-learn/src/App.tsx, apps/Cat-learn/src/components/AppShell.tsx

import SwiftUI

public struct AppShellView: View {
    @ObservedObject var store: AppStore
    @ObservedObject var networkMonitor: NetworkMonitor

    private let primaryTabs: [(id: RouteId, label: String, icon: String, activeIcon: String)] = [
        (.review, "Review", "rectangle.stack", "rectangle.stack.fill"),
        (.roadmap, "Roadmap", "map", "map.fill"),
        (.stats, "Stats", "chart.bar", "chart.bar.fill"),
        (.profile, "Profile", "person", "person.fill"),
        (.settings, "Settings", "gearshape", "gearshape.fill"),
    ]

    private var hasConfiguredServer: Bool {
        !store.aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        let palette = TrackPalette.palette(for: store.activeTrack, darkMode: store.darkMode)

        ZStack(alignment: .top) {
            palette.background
                .ignoresSafeArea()

            routedView(palette: palette)
                .id(store.route.rawValue)
                .transition(routeTransition)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeOut(duration: 0.2), value: store.route)

            if !networkMonitor.isOnline {
                OfflineBannerView(palette: palette)
                    .padding(.top, 8)
                    .zIndex(40)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 24, coordinateSpace: .local)
                .onEnded { value in
                    // Port of AppShell.tsx left-edge swipe back (x <= 28, dx >= 70, |dy| < 60)
                    guard store.canGoBack else { return }
                    if value.startLocation.x <= 28,
                       value.translation.width >= 70,
                       abs(value.translation.height) < 60 {
                        store.goBack()
                    }
                }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if let toast = store.toastMessage {
                    ToastPillView(message: toast, palette: palette)
                        .padding(.horizontal, 16)
                }

                if networkMonitor.isOnline {
                    syncStatusPill(palette: palette)
                }

                if store.route.showsBottomNav {
                    bottomTabBar(palette: palette)
                }
            }
        }
        .tint(palette.primary)
        .task {
            await store.performLaunchSyncIfNeeded()
        }
    }

    @ViewBuilder
    private func syncStatusPill(palette: TrackPalette) -> some View {
        if store.syncStatus == .syncing || store.syncStatus == .loading {
            HStack(spacing: 6) {
                Circle()
                    .fill(palette.primary)
                    .frame(width: 7, height: 7)
                Text(store.syncStatus == .loading ? "Loading…" : "Syncing…")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(palette.surface.opacity(0.92)))
            .overlay(Capsule().stroke(palette.line, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
        } else if store.syncStatus == .offline && hasConfiguredServer {
            Button {
                Task {
                    let ok = await store.syncWithServer()
                    store.showToast(ok ? "Synced with server" : (store.lastSyncError ?? "Server offline"))
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(palette.onWarning)
                        .frame(width: 7, height: 7)
                    Text("Server offline · Local SQLite · Retry")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onWarning)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(palette.warning))
                .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(PressScaleButtonStyle())
            .padding(.bottom, store.route.showsBottomNav ? 2 : 8)
        }
    }

    private var routeTransition: AnyTransition {
        switch store.navDirection {
        case .push:
            return .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            )
        case .pop:
            return .asymmetric(
                insertion: .move(edge: .leading).combined(with: .opacity),
                removal: .move(edge: .trailing).combined(with: .opacity)
            )
        case .tab:
            return .opacity
        }
    }

    @ViewBuilder
    private func routedView(palette: TrackPalette) -> some View {
        switch store.route {
        case .review:
            ReviewView(store: store, palette: palette)
        case .roadmap:
            RoadmapView(store: store, palette: palette)
        case .stats:
            StatsView(store: store, palette: palette)
        case .profile:
            ProfileView(store: store, palette: palette)
        case .settings:
            SettingsView(store: store, palette: palette)
        case .srsSession:
            SRSSessionView(store: store, palette: palette)
        case .stagePractice:
            StagePracticeView(store: store, palette: palette)
        case .flashcards:
            FlashcardsView(store: store, palette: palette)
        case .tests:
            TestsView(store: store, palette: palette)
        case .dailyNews:
            DailyNewsView(store: store, palette: palette)
        case .kanjiVocab:
            KanjiVocabView(store: store, palette: palette)
        case .listening:
            ListeningView(store: store, palette: palette)
        case .aiStudio:
            AITutorView(store: store, palette: palette)
        case .grammarList:
            GrammarDeckView(store: store, palette: palette)
        case .grammarPoint:
            GrammarPointView(store: store, palette: palette)
        case .saved:
            SavedGrammarView(store: store, palette: palette)
        case .notifications:
            NotificationsView(store: store, palette: palette)
        }
    }

    private func isPrimaryActive(_ tabId: RouteId) -> Bool {
        if tabId == .review {
            return store.route == .review || store.route == .grammarPoint
        }
        return store.route == tabId
    }

    private func bottomTabBar(palette: TrackPalette) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.line.opacity(0.7))
                .frame(height: 1)

            HStack(spacing: 4) {
                ForEach(primaryTabs, id: \.id) { tab in
                    let active = isPrimaryActive(tab.id)
                    Button {
                        store.navigate(to: tab.id)
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: active ? tab.activeIcon : tab.icon)
                                .font(.system(size: 19, weight: active ? .semibold : .regular))
                                .foregroundColor(active ? palette.primary : palette.ink2)
                            Text(tab.label)
                                .font(CatFont.labelSm)
                                .foregroundColor(active ? palette.primary : palette.ink2)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(active ? palette.primarySoft : Color.clear)
                        )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel(tab.label)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 6)
        }
        .background(palette.surface.opacity(0.84))
        .background(.ultraThinMaterial)
    }
}
