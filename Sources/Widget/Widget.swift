import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ClaudeIslandWidgets: WidgetBundle {
    var body: some Widget { ClaudeLiveActivity() }
}

extension Phase {
    var tint: Color {
        switch self {
        case .working: Color(red: 0.85, green: 0.47, blue: 0.34)
        case .needsYou: .yellow
        case .done: .green
        case .idle: .gray
        }
    }
}

struct Burst: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        for i in 0..<10 {
            let a = Double(i) / 10 * 2 * .pi - .pi / 2
            let len = R * (i.isMultiple(of: 2) ? 1 : 0.82)
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + cos(a) * len, y: c.y + sin(a) * len))
        }
        return p.strokedPath(.init(lineWidth: R * 0.24, lineCap: .round))
    }
}

struct PhaseIcon: View {
    let phase: Phase
    var size: CGFloat = 15
    var body: some View {
        Group {
            switch phase {
            case .needsYou: Image(systemName: "hand.raised.fill").resizable().scaledToFit()
            case .done: Image(systemName: "checkmark.circle.fill").resizable().scaledToFit()
            case .working, .idle: Burst()
            }
        }
        .foregroundStyle(phase.tint)
        .frame(width: size, height: size)
    }
}

struct Elapsed: View {
    let since: Date
    var body: some View {
        Text(since, style: .timer)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}

struct CompactStatus: View {
    let state: ClaudeActivity.ContentState
    var body: some View {
        switch state.phase {
        case .needsYou:
            Text(state.needsYou > 1 ? "\(state.needsYou) need you" : "Needs you")
                .fontWeight(.semibold).foregroundStyle(Phase.needsYou.tint)
        case .working:
            if state.working > 1 {
                Text("\(state.working) running").foregroundStyle(Phase.working.tint)
            } else if let lead = state.lead {
                Elapsed(since: lead.since).foregroundStyle(Phase.working.tint).frame(maxWidth: 46)
            }
        case .done:
            Text(state.done > 1 ? "\(state.done) done" : "Done").foregroundStyle(Phase.done.tint)
        case .idle:
            Text("Idle").foregroundStyle(.secondary)
        }
    }
}

struct SessionRow: View {
    let s: SessionInfo
    var body: some View {
        HStack(spacing: 10) {
            PhaseIcon(phase: s.phase, size: 17)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(s.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if s.phase != .done {
                Elapsed(since: s.since).font(.system(size: 11)).foregroundStyle(.secondary).frame(width: 52)
            }
        }
    }
}

struct SessionList: View {
    let state: ClaudeActivity.ContentState
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if state.sessions.isEmpty {
                HStack(spacing: 10) {
                    PhaseIcon(phase: .idle, size: 17)
                    Text("Nothing running").font(.system(size: 13)).foregroundStyle(.secondary)
                    Spacer()
                }
            }
            ForEach(state.sessions) { SessionRow(s: $0) }
            let more = state.working + state.needsYou + state.done - state.sessions.count
            if more > 0 { Text("+\(more) more").font(.system(size: 11)).foregroundStyle(.secondary) }
        }
    }
}

struct ClaudeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ClaudeActivity.self) { ctx in
            SessionList(state: ctx.state)
                .padding(14)
                .opacity(ctx.isStale ? 0.5 : 1)
                .widgetURL(link)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    SessionList(state: ctx.state).opacity(ctx.isStale ? 0.5 : 1)
                }
            } compactLeading: {
                PhaseIcon(phase: ctx.state.phase).opacity(ctx.isStale ? 0.5 : 1)
            } compactTrailing: {
                CompactStatus(state: ctx.state).font(.system(size: 12, weight: .medium))
            } minimal: {
                PhaseIcon(phase: ctx.state.phase)
            }
            .keylineTint(ctx.state.phase.tint)
            .widgetURL(link)
        }
    }

    var link: URL {
        URL(string: "claudeisland://open")!
    }
}
