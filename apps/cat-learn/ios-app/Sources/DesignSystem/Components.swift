// Port of src/components/TrackSwitcher.tsx, AppBar.tsx, OfflineIndicator.tsx, IosSheet.tsx, and StatsView donut SVG
// Evidence: apps/Cat-learn/src/components/*.tsx

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Track Switcher (src/components/TrackSwitcher.tsx)

public struct TrackSwitcherView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(TrackKey.allCases) { key in
                let isSelected = store.activeTrack == key
                let label = TracksData.trackMeta[key]?.shortName ?? key.rawValue.uppercased()
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.setActiveTrack(key)
                    }
                } label: {
                    Text(label)
                        .font(CatFont.labelSm)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 6)
                        .foregroundColor(isSelected ? palette.onPrimary : palette.ink2)
                        .background(
                            Capsule()
                                .fill(isSelected ? palette.primary : Color.clear)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(palette.surface2)
                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
        )
    }
}

// MARK: - Main App Bar (src/components/AppBar.tsx L5-79)

public struct MainAppBarView: View {
    let title: String
    var kicker: String = "Bunpro"
    var showBack: Bool = false
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if showBack {
                    Button {
                        store.goBack()
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                            Text(store.backLabel)
                                .font(CatFont.labelLg)
                                .lineLimit(1)
                        }
                        .foregroundColor(palette.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.primarySoft.opacity(0.65)))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Spacer(minLength: 4)

                    Text(title)
                        .font(CatFont.titleLg)
                        .foregroundColor(palette.ink)
                        .lineLimit(1)

                    Spacer(minLength: 4)
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(kicker.uppercased())
                            .font(CatFont.labelSm)
                            .tracking(0.8)
                            .foregroundColor(palette.primary)
                        Text(title)
                            .font(CatFont.displayLgMobile)
                            .foregroundColor(palette.ink)
                            .lineLimit(1)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        store.navigate(to: .saved)
                    } label: {
                        Image(systemName: "bookmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(palette.ink)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(palette.surface))
                            .overlay(Circle().stroke(palette.line, lineWidth: 1))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Saved Grammar")

                    Button {
                        store.navigate(to: .notifications)
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(palette.ink)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(palette.surface))
                                .overlay(Circle().stroke(palette.line, lineWidth: 1))

                            if store.unreadCount > 0 {
                                Text("\(store.unreadCount)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(palette.onPrimary)
                                    .frame(width: 17, height: 17)
                                    .background(Circle().fill(palette.primary))
                                    .offset(x: 2, y: -2)
                            }
                        }
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Notifications")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(palette.background.opacity(0.92))
            .background(.ultraThinMaterial)

            Rectangle()
                .fill(palette.line.opacity(0.6))
                .frame(height: 1)
        }
    }
}

// MARK: - Sub Page Header (src/components/AppBar.tsx L81-120)

public struct SubPageHeaderView<RightContent: View>: View {
    let title: String
    var subtitle: String? = nil
    @ObservedObject var store: AppStore
    let palette: TrackPalette
    @ViewBuilder let rightSlot: () -> RightContent

    public init(
        title: String,
        subtitle: String? = nil,
        store: AppStore,
        palette: TrackPalette,
        @ViewBuilder rightSlot: @escaping () -> RightContent = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.store = store
        self.palette = palette
        self.rightSlot = rightSlot
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    store.goBack()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                        Text(store.backLabel)
                            .font(CatFont.labelMd)
                            .lineLimit(1)
                    }
                    .foregroundColor(palette.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primarySoft.opacity(0.55)))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Back to \(store.backLabel)")

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                rightSlot()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(palette.background.opacity(0.92))
            .background(.ultraThinMaterial)

            Rectangle()
                .fill(palette.line.opacity(0.6))
                .frame(height: 1)
        }
    }
}

// MARK: - Card, Progress Bar, Toast & Offline Banner

public struct SurfaceCardModifier: ViewModifier {
    let palette: TrackPalette
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 16
    var borderColor: Color? = nil
    var backgroundColor: Color? = nil

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor ?? palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor ?? palette.line, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

public extension View {
    func catCard(
        palette: TrackPalette,
        cornerRadius: CGFloat = 24,
        padding: CGFloat = 16,
        borderColor: Color? = nil,
        backgroundColor: Color? = nil
    ) -> some View {
        modifier(
            SurfaceCardModifier(
                palette: palette,
                cornerRadius: cornerRadius,
                padding: padding,
                borderColor: borderColor,
                backgroundColor: backgroundColor
            )
        )
    }
}

public struct ProgressBarView: View {
    let progress: Double // 0.0...1.0
    let palette: TrackPalette
    var trackColor: Color? = nil
    var height: CGFloat = 10

    public var body: some View {
        GeometryReader { geo in
            let clamped = min(1.0, max(0.0, progress))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor ?? palette.surface)
                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                if clamped > 0 {
                    Capsule()
                        .fill(palette.primary)
                        .frame(width: max(height, geo.size.width * clamped))
                        .animation(.easeOut(duration: 0.2), value: clamped)
                }
            }
        }
        .frame(height: height)
    }
}

public struct ToastPillView: View {
    let message: String
    let palette: TrackPalette

    public var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(palette.secondary)
                .frame(width: 8, height: 8)
            Text(message)
                .font(CatFont.labelMd)
                .foregroundColor(palette.onInverse)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Capsule().fill(palette.inverse))
        .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// Port of src/components/OfflineIndicator.tsx
public struct OfflineBannerView: View {
    let palette: TrackPalette

    public var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(palette.onWarning)
                .frame(width: 8, height: 8)
            Text("Offline Mode — Study decks & SRS available")
                .font(CatFont.labelSm)
                .foregroundColor(palette.onWarning)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Capsule().fill(palette.warning))
        .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 2)
    }
}

// MARK: - iOS 16 Layout Protocol for Inline Ruby & Tappable Segments (DailyNewsView)

public struct FlowLayout: Layout {
    public var spacing: CGFloat = 2
    public var lineSpacing: CGFloat = 6

    public init(spacing: CGFloat = 2, lineSpacing: CGFloat = 6) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 360
        let rows = computeRows(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = rows.reduce(CGFloat(0)) { acc, row in
            acc + row.height
        } + CGFloat(max(0, rows.count - 1)) * lineSpacing
        return CGSize(width: maxWidth, height: totalHeight)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for item in row.items {
                let yOffset = row.height - item.size.height
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y + yOffset),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct RowItem {
        let index: Int
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem]
        var height: CGFloat
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var currentItems: [RowItem] = []
        var currentWidth: CGFloat = 0
        var currentHeight: CGFloat = 0

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            let addedWidth = currentItems.isEmpty ? size.width : size.width + spacing
            if !currentItems.isEmpty && currentWidth + addedWidth > maxWidth {
                rows.append(Row(items: currentItems, height: currentHeight))
                currentItems = [RowItem(index: index, size: size)]
                currentWidth = size.width
                currentHeight = size.height
            } else {
                currentItems.append(RowItem(index: index, size: size))
                currentWidth += addedWidth
                currentHeight = max(currentHeight, size.height)
            }
        }
        if !currentItems.isEmpty {
            rows.append(Row(items: currentItems, height: currentHeight))
        }
        return rows
    }
}

// MARK: - Donut Chart (Port of StatsView.tsx L16-23, L124-170)

public struct DonutChartView: View {
    let breakdown: RetentionBreakdown
    let palette: TrackPalette

    public var body: some View {
        let mFrac = breakdown.masteredPct > 0 ? Double(max(4, breakdown.masteredPct)) / 100.0 : 0.0
        let lFrac = breakdown.learningPct > 0 ? Double(max(4, breakdown.learningPct)) / 100.0 : 0.0
        let nFrac = breakdown.newPct > 0 ? Double(max(2, breakdown.newPct)) / 100.0 : 0.0

        let gap = 0.02
        let mEnd = mFrac > 0 ? max(0.04, mFrac - gap) : 0.0
        let lStart = mFrac
        let lEnd = lFrac > 0 ? min(0.98, lStart + max(0.03, lFrac - gap)) : lStart
        let nStart = min(0.98, lStart + lFrac)
        let nEnd = nFrac > 0 ? min(1.0, nStart + max(0.02, nFrac - gap)) : nStart

        ZStack {
            Circle()
                .stroke(palette.surface2, lineWidth: 16)

            if breakdown.masteredPct > 0 && mEnd > 0 {
                Circle()
                    .trim(from: 0, to: mEnd)
                    .stroke(palette.primary, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }

            if breakdown.learningPct > 0 && lEnd > lStart {
                Circle()
                    .trim(from: lStart, to: lEnd)
                    .stroke(palette.secondary, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }

            if breakdown.newPct > 0 && nEnd > nStart {
                Circle()
                    .trim(from: nStart, to: nEnd)
                    .stroke(palette.tertiary, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 2) {
                Text(String(format: "%.1f%%", breakdown.retentionPct))
                    .font(CatFont.displayLgMobile)
                    .monospacedDigit()
                    .foregroundColor(palette.ink)
                Text("Retention")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
            }
        }
        .frame(width: 172, height: 172)
    }
}

// MARK: - UIKit Share Sheet Wrapper (iOS 16+)

#if canImport(UIKit)
public struct ActivityShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    public init(activityItems: [Any]) {
        self.activityItems = activityItems
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
