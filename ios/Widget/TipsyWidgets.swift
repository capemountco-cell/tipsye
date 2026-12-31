import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TipsyWidgets: WidgetBundle {
    var body: some Widget {
        EarningsWidget()
        ShiftLiveActivity()
    }
}

// MARK: Shared pieces

struct ShiftClock: View {
    var start: Date
    var paused: Double?
    var body: some View {
        Group {
            if let paused {
                Text(Duration.seconds(paused).formatted(.time(pattern: .hourMinuteSecond)))
            } else {
                Text(timerInterval: start...start.addingTimeInterval(7 * 86_400), countsDown: false)
            }
        }
        .monospacedDigit()
    }
}

struct WidgetPill<I: AppIntent>: View {
    var title: String
    var symbol: String?
    var prominent = false
    var tint: Color = Palette.text
    var intent: I
    var body: some View {
        Button(intent: intent) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(prominent ? Palette.pillText : tint) }
                if !title.isEmpty { Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
            }
            .foregroundStyle(prominent ? Palette.pillText : Palette.text)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(prominent ? Palette.pill : Palette.control, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: prominent ? 0 : 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: Home and Lock Screen widget

struct EarningsEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot?
}

struct EarningsProvider: TimelineProvider {
    static var sample: WidgetSnapshot {
        WidgetSnapshot(tonightNetCents: 21_400, tonightHourlyCents: 3_570, weekNetCents: 84_250,
                       nightEnds: .distantFuture, weekEnds: .distantFuture)
    }
    func placeholder(in context: Context) -> EarningsEntry { EarningsEntry(date: Date(), snapshot: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (EarningsEntry) -> Void) {
        completion(EarningsEntry(date: Date(), snapshot: context.isPreview ? Self.sample : SharedContainer.readSnapshot()?.rolled(to: Date())))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<EarningsEntry>) -> Void) {
        let now = Date()
        guard let s = SharedContainer.readSnapshot() else {
            return completion(Timeline(entries: [EarningsEntry(date: now, snapshot: nil)], policy: .after(now.addingTimeInterval(3600))))
        }
        let dates = [now] + Set([s.nightEnds, s.weekEnds]).filter { $0 > now }.sorted()
        completion(Timeline(entries: dates.map { EarningsEntry(date: $0, snapshot: s.rolled(to: $0)) }, policy: .never))
    }
}

struct EarningsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TipsyEarnings", provider: EarningsProvider()) { entry in
            EarningsWidgetView(entry: entry)
        }
        .configurationDisplayName("Tonight’s tips")
        .description("Your take-home tonight and this week. Start a shift or log a tip without opening Tipsy.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct EarningsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: EarningsEntry

    private var s: WidgetSnapshot? { entry.snapshot }
    private var net: Int { s?.active?.netCents ?? s?.tonightNetCents ?? 0 }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(s == nil ? "Tipsy" : "\(Money.string(net, showCents: false)) tonight").containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: "dollarsign.circle.fill").font(.caption)
                Text(s == nil ? "Tips" : Money.compact(net)).font(.headline).minimumScaleFactor(0.6).lineLimit(1)
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(s?.active == nil ? "Tonight" : "On shift").font(.caption.weight(.semibold))
                Text(s == nil ? "Open Tipsy" : Money.string(net, showCents: false)).font(.title2.weight(.semibold))
                if let a = s?.active { ShiftClock(start: a.timerStart, paused: a.pausedSeconds).font(.caption) }
                else if let s { Text("\(Money.string(s.weekNetCents, showCents: false)) this week").font(.caption) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        default:
            home
                .environment(\.colorScheme, .dark)
                .containerBackground(for: .widget) {
                    ZStack {
                        Color(uiColor: UIColor(hex: 0x120B19))
                        RadialGradient(colors: [Color(uiColor: UIColor(hex: 0xFFB84D, alpha: 0.28)), .clear], center: .topTrailing, startRadius: 0, endRadius: 190)
                        RadialGradient(colors: [Color(uiColor: UIColor(hex: 0xB14DFF, alpha: 0.22)), .clear], center: .bottomLeading, startRadius: 0, endRadius: 200)
                    }
                }
        }
    }

    private var numbers: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(s?.active == nil ? "Tonight" : (s?.active?.workplace ?? "On shift"))
                .font(.footnote.weight(.semibold)).foregroundStyle(Palette.secondary).lineLimit(1)
            Text(s == nil ? "Tipsy" : Money.string(net, showCents: false))
                .font(.system(size: 38, weight: .semibold)).tracking(-1).lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(Palette.text)
            Spacer(minLength: 0)
            if let a = s?.active {
                ShiftClock(start: a.timerStart, paused: a.pausedSeconds).font(.headline).foregroundStyle(Palette.accent)
            } else if let h = s?.tonightHourlyCents {
                Text("\(Money.string(h)) an hour").font(.footnote.weight(.semibold)).foregroundStyle(Palette.accent)
            }
            Text(s.map { "\(Money.string($0.weekNetCents, showCents: false)) this week" } ?? "Tap to see your tips")
                .font(.footnote).foregroundStyle(Palette.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private var home: some View {
        if family == .systemMedium {
            HStack(spacing: 14) {
                numbers
                if s?.active != nil {
                    VStack(spacing: 6) {
                        Text("Quick cash").font(.footnote.weight(.semibold)).foregroundStyle(Palette.secondary)
                        HStack(spacing: 6) {
                            WidgetPill(title: "+$5", intent: LogTipIntent(.cash, cents: 500))
                            WidgetPill(title: "+$10", intent: LogTipIntent(.cash, cents: 1000))
                        }
                        WidgetPill(title: "+$20", prominent: true, intent: LogTipIntent(.cash, cents: 2000))
                    }
                    .frame(maxWidth: 140)
                } else {
                    WidgetPill(title: "Start shift", symbol: "play.fill", prominent: true, intent: StartShiftIntent()).frame(maxWidth: 140)
                }
            }
        } else {
            numbers
        }
    }
}

// MARK: Live Activity

struct ShiftLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ShiftAttributes.self) { context in
            VStack(spacing: 10) {
                ActivitySummary(attributes: context.attributes, state: context.state)
                if context.state.finishedMinutes == nil { ActivityButtons(state: context.state) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .environment(\.colorScheme, .dark)
            .activityBackgroundTint(Color(uiColor: UIColor(hex: 0x140C1C, alpha: 0.92)))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        ActivitySummary(attributes: context.attributes, state: context.state)
                        if context.state.finishedMinutes == nil { ActivityButtons(state: context.state) }
                    }
                }
            } compactLeading: {
                Text(Money.compact(context.state.netCents)).font(.subheadline.weight(.semibold)).foregroundStyle(Color(uiColor: UIColor(hex: 0xFFC766)))
            } compactTrailing: {
                if let m = context.state.finishedMinutes {
                    Text(Rate.hoursText(minutes: m)).font(.subheadline)
                } else {
                    ShiftClock(start: context.state.timerStart, paused: context.state.pausedSeconds)
                        .font(.subheadline).multilineTextAlignment(.trailing).frame(maxWidth: 58)
                }
            } minimal: {
                Text(Money.compact(context.state.netCents)).font(.caption2.weight(.semibold)).minimumScaleFactor(0.6)
                    .foregroundStyle(Color(uiColor: UIColor(hex: 0xFFC766)))
            }
            .keylineTint(Color(uiColor: UIColor(hex: 0xFFC766)))
        }
    }
}

private struct ActivitySummary: View {
    var attributes: ShiftAttributes
    var state: ShiftAttributes.ContentState

    private var title: String {
        if state.finishedMinutes != nil { return "Shift finished" }
        if state.pausedSeconds != nil { return "On break" }
        return attributes.workplace ?? "On shift"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.secondary).lineLimit(1)
                if let m = state.finishedMinutes {
                    Text(Rate.hoursText(minutes: m)).font(.title2.weight(.semibold))
                } else {
                    ShiftClock(start: state.timerStart, paused: state.pausedSeconds).font(.title2.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 1) {
                Text(state.finishedMinutes != nil ? state.hourlyCents.map { "\(Money.string($0)) an hour" } ?? "Take-home" : "Take-home")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Palette.secondary)
                Text(Money.string(state.netCents)).font(.title2.weight(.semibold)).foregroundStyle(Palette.accent).monospacedDigit()
                    .contentTransition(.numericText())
            }
            if state.finishedMinutes == nil && !state.confirmingFinish {
                Button(intent: AdjustActivityIntent(kind: state.kind, confirming: true)) {
                    Image(systemName: "stop.fill").font(.body).foregroundStyle(Palette.text)
                        .frame(width: 44, height: 44).background(Palette.control, in: Circle())
                }
                .buttonStyle(.plain).accessibilityLabel("Finish shift")
            }
        }
        .foregroundStyle(Palette.text)
        .environment(\.colorScheme, .dark)
    }
}

private struct ActivityButtons: View {
    var state: ShiftAttributes.ContentState
    var body: some View {
        HStack(spacing: 7) {
            if state.confirmingFinish {
                WidgetPill(title: "Keep going", intent: AdjustActivityIntent(kind: state.kind, confirming: false))
                WidgetPill(title: "Finish shift", prominent: true, intent: FinishShiftIntent())
            } else {
                WidgetPill(title: state.kind.title, symbol: state.kind.symbol, tint: state.kind.color,
                           intent: AdjustActivityIntent(kind: state.kind == .cash ? .card : .cash, confirming: false))
                    .accessibilityLabel("Logging \(state.kind.title). Tap to switch.")
                WidgetPill(title: "+$5", intent: LogTipIntent(state.kind, cents: 500))
                WidgetPill(title: "+$10", intent: LogTipIntent(state.kind, cents: 1000))
                WidgetPill(title: "+$20", intent: LogTipIntent(state.kind, cents: 2000))
            }
        }
        .environment(\.colorScheme, .dark)
    }
}
