// Port of src/views/NotificationsView.tsx
// Evidence: apps/Cat-learn/src/views/NotificationsView.tsx

import SwiftUI

public struct NotificationsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    private var todayItems: [NotificationItem] {
        store.notifications.filter { $0.section == .today }
    }

    private var earlierItems: [NotificationItem] {
        store.notifications.filter { $0.section != .today }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if store.notifications.isEmpty {
                    emptyStateCard
                } else {
                    if !todayItems.isEmpty {
                        sectionBlock(title: "Today", items: todayItems)
                    }
                    if !earlierItems.isEmpty {
                        sectionBlock(title: "Earlier", items: earlierItems)
                    }
                }
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: "Notifications",
                subtitle: store.unreadCount > 0
                    ? "\(store.unreadCount) unread \(store.unreadCount == 1 ? "reminder" : "reminders")"
                    : "All caught up",
                store: store,
                palette: palette
            ) {
                Button {
                    store.haptic(.light)
                    store.markAllNotificationsRead()
                    store.showToast("All notifications marked read")
                } label: {
                    Text("Mark all read")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.primarySoft))
                }
                .disabled(store.unreadCount == 0)
                .opacity(store.unreadCount == 0 ? 0.55 : 1.0)
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    private func sectionBlock(title: String, items: [NotificationItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 10) {
                ForEach(items) { item in
                    notificationCard(item)
                }
            }
        }
    }

    private func notificationCard(_ item: NotificationItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                handleOpenNotification(item)
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(iconBg(item.iconStyle))
                            .frame(width: 40, height: 40)
                        Image(systemName: item.sfSymbol)
                            .font(.system(size: 17))
                            .foregroundColor(iconFg(item.iconStyle))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.title)
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                            Spacer()
                            if item.unread {
                                Circle()
                                    .fill(palette.primary)
                                    .frame(width: 8, height: 8)
                            }
                        }
                        Text(item.body)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                            .multilineTextAlignment(.leading)
                        Text(item.time)
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressScaleButtonStyle())

            Button {
                store.haptic(.light)
                store.dismissNotification(item.id)
                store.showToast("Notification dismissed")
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(palette.ink2)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Dismiss \(item.title)")
        }
        .catCard(
            palette: palette,
            borderColor: item.unread ? palette.primary : palette.line
        )
    }

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(palette.surface2).frame(width: 48, height: 48)
                Image(systemName: "bell.slash")
                    .font(.system(size: 20))
                    .foregroundColor(palette.ink2)
            }
            Text("All caught up")
                .font(CatFont.titleLg)
                .foregroundColor(palette.ink)
            Text("You have no unread study reminders right now.")
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink2)
            Button {
                store.navigate(to: .review)
            } label: {
                Text("Back to Review Hub")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .catCard(palette: palette, padding: 28)
    }

    private func iconBg(_ style: NotificationIconStyle) -> Color {
        switch style {
        case .primarySoft: return palette.primarySoft
        case .secondary: return palette.secondary
        case .tertiary: return palette.tertiary
        case .surface2: return palette.surface2
        }
    }

    private func iconFg(_ style: NotificationIconStyle) -> Color {
        switch style {
        case .primarySoft: return palette.onPrimarySoft
        case .secondary: return palette.onSecondary
        case .tertiary: return palette.onTertiary
        case .surface2: return palette.onSurface2
        }
    }

    private func handleOpenNotification(_ item: NotificationItem) {
        store.haptic(.selection)
        if item.unread {
            store.markNotificationRead(item.id)
        }
        let target = item.targetRoute ?? TracksData.notificationTargets[item.id] ?? .review
        store.navigate(to: target, grammarId: item.targetGrammarId)
    }
}
