import Foundation

struct Tracker {
    struct Change { var alert: SessionInfo? }

    static let doneLifetime: TimeInterval = 15 * 60
    static let waitLifetime: TimeInterval = 30 * 60
    private var seenRunning: Set<String> = []
    private var last: [String: Phase] = [:]
    private var finished: [String: Date] = [:]

    mutating func update(_ raw: [RawSession], claudeSeen: Bool, now: Date = .now,
                         activity: (String) -> String) -> (ClaudeActivity.ContentState, Change) {
        var infos: [SessionInfo] = []
        var alert: SessionInfo?

        for s in raw {
            let phase: Phase
            var since = s.since
            if s.status == "busy" || s.status == "shell" { seenRunning.insert(s.id) }
            guard seenRunning.contains(s.id) else { continue }
            switch s.status {
            case "busy", "shell":
                finished[s.id] = nil
                phase = .working
            case "idle":
                if last[s.id] == .working || last[s.id] == .needsYou { finished[s.id] = now }
                if let at = finished[s.id], now.timeIntervalSince(at) > (claudeSeen ? 4 : Self.doneLifetime) {
                    finished[s.id] = nil
                }
                phase = finished[s.id] == nil ? .idle : .done
                since = finished[s.id] ?? since
            default:
                finished[s.id] = nil
                phase = now.timeIntervalSince(s.since) > Self.waitLifetime ? .idle : .needsYou
            }

            let detail: String
            switch phase {
            case .working: detail = activity(s.id)
            case .needsYou: detail = Self.waitingText(s.waitingFor)
            case .done: detail = "Finished"
            case .idle: detail = "Idle"
            }
            let info = SessionInfo(id: s.id, name: String(s.name.prefix(60)), phase: phase, detail: detail, since: since)
            if let before = last[s.id], before != phase, phase == .needsYou || phase == .done {
                if alert == nil || phase == .needsYou { alert = info }
            }
            last[s.id] = phase
            if phase != .idle { infos.append(info) }
        }
        let live = Set(raw.map(\.id))
        last = last.filter { live.contains($0.key) }
        finished = finished.filter { live.contains($0.key) }
        seenRunning.formIntersection(live)

        let rank: [Phase: Int] = [.needsYou: 0, .working: 1, .done: 2, .idle: 3]
        infos.sort { (rank[$0.phase]!, $1.since) < (rank[$1.phase]!, $0.since) }
        func count(_ p: Phase) -> Int { infos.filter { $0.phase == p }.count }
        let state = ClaudeActivity.ContentState(sessions: Array(infos.prefix(3)), working: count(.working),
                                                needsYou: count(.needsYou), done: count(.done))
        return (state, Change(alert: alert))
    }

    static func waitingText(_ reason: String?) -> String {
        guard let reason, !reason.isEmpty else { return "Waiting on you" }
        return String((reason.prefix(1).uppercased() + reason.dropFirst()).prefix(70))
    }
}
