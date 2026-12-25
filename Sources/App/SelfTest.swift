import Foundation

enum SelfTest {
    static func run() -> Bool {
        var ok = true
        func check(_ name: String, _ pass: Bool) { print(pass ? "PASS" : "FAIL", name); ok = ok && pass }
        func s(_ status: String, _ id: String = "a", _ why: String? = nil) -> RawSession {
            .init(id: id, name: id, status: status, waitingFor: why, since: .now, prompted: true)
        }
        var t = Tracker()
        let now = Date()
        func step(_ raw: [RawSession], seen: Bool = false, at dt: TimeInterval) -> (ClaudeActivity.ContentState, Tracker.Change) {
            t.update(raw, claudeSeen: seen, now: now + dt) { _ in "Thinking" }
        }
        var r = step([s("idle")], at: 0)
        check("already idle at launch shows nothing, no alert", r.0.sessions.isEmpty && r.1.alert == nil)
        r = step([s("busy")], at: 1)
        check("busy is working without an alert", r.0.phase == .working && r.1.alert == nil)
        r = step([s("waiting", "a", "permission prompt")], at: 2)
        check("waiting alerts once", r.0.phase == .needsYou && r.1.alert?.phase == .needsYou)
        r = step([s("waiting", "a", "permission prompt")], at: 3)
        check("no repeat alert while waiting", r.1.alert == nil && r.0.lead?.detail == "Permission prompt")
        r = step([s("busy")], at: 4)
        check("approved goes back to working", r.0.phase == .working && r.1.alert == nil)
        r = step([s("idle")], at: 5)
        check("finishing alerts", r.0.phase == .done && r.1.alert?.phase == .done)
        r = step([s("idle")], at: 60)
        check("done stays until seen", r.0.phase == .done)
        r = step([s("idle")], seen: true, at: 61)
        check("done clears once Claude is in front", r.0.phase == .idle)
        r = step([s("waiting", "old", "permission prompt")], at: 65)
        check("old session already waiting is ignored", r.0.sessions.isEmpty && r.1.alert == nil)
        _ = step([s("busy", "c")], at: 66)
        r = step([s("busy", "b"), s("waiting", "c"), s("busy", "d"), s("busy", "e")], at: 70)
        check("blocked session comes first, list capped at 3", r.0.lead?.id == "c" && r.0.sessions.count == 3 && r.0.working == 3)
        r = step([s("waiting", "c")], at: 70 + Tracker.waitLifetime)
        check("a prompt left for 30 min drops off", r.0.sessions.isEmpty)
        return ok
    }
}
