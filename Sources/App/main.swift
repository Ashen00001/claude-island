import ActivityKit
import AppKit
import ServiceManagement

setbuf(stdout, nil)

@MainActor
final class Island: NSObject, NSApplicationDelegate {
    static let claudeID = "com.anthropic.claudefordesktop"
    let demo = CommandLine.arguments.contains("--demo")
    let began = Date()
    var activity: Activity<ClaudeActivity>?
    var tracker = Tracker()
    var shown: ClaudeActivity.ContentState?
    var lastPush = Date.distantPast
    var hiddenByUser = false
    var starting = false
    var retryAfter = Date.distantPast
    var napBlocker: NSObjectProtocol?

    lazy var anchor: NSPanel = {
        let p = NSPanel(contentRect: .init(x: 0, y: 0, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
        p.alphaValue = 0.01
        p.level = .statusBar
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return p
    }()

    func applicationDidFinishLaunching(_ note: Notification) {
        napBlocker = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching Claude sessions")
        Task {
            let old = Activity<ClaudeActivity>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
            if let keep = old.first { adopt(keep) }
            for extra in old.dropFirst() { await extra.end(nil, dismissalPolicy: .immediate) }
            while true {
                await tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        hiddenByUser = false
        retryAfter = .distantPast
        return false
    }

    func application(_ app: NSApplication, open urls: [URL]) {
        NSWorkspace.shared.open(URL(string: "claude://code/main-window?source=desktop_action")!)
    }

    func tick() async {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.claudeID
        let raw = demo ? Demo.sessions(at: Date().timeIntervalSince(began), began: began) : SessionReader.read()
        let (state, change) = tracker.update(raw, claudeSeen: front && !demo) { [demo] in
            demo ? Demo.activity($0) : SessionReader.activity(for: $0)
        }

        guard let activity else {
            if !hiddenByUser, Date() > retryAfter { await start(state) }
            return
        }
        guard state != shown || Date().timeIntervalSince(lastPush) > 240 else { return }
        var alert: AlertConfiguration?
        if let a = change.alert, a.phase == .needsYou || !front || demo {
            let title: LocalizedStringResource = a.phase == .needsYou ? "Claude needs you" : "Claude finished"
            alert = AlertConfiguration(title: title, body: "\(a.name)", sound: .default)
            print("alert", a.phase.rawValue, a.name)
        }
        await activity.update(content(state), alertConfiguration: alert)
        shown = state
        lastPush = .now
        print("push", state.phase.rawValue, "w\(state.working) n\(state.needsYou) d\(state.done)", state.lead?.detail ?? "")
    }

    func content(_ s: ClaudeActivity.ContentState) -> ActivityContent<ClaudeActivity.ContentState> {
        .init(state: s, staleDate: .now + 600, relevanceScore: s.needsYou > 0 ? 100 : 50)
    }

    func start(_ state: ClaudeActivity.ContentState) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("Live Activities are turned off in System Settings")
            retryAfter = .now + 60
            return
        }
        // macOS only lets a frontmost app start one, so wait for a pause in typing before borrowing focus.
        let quiet = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        guard quiet > 3, !starting else { return }
        starting = true
        defer { starting = false }

        let previous = NSWorkspace.shared.frontmostApplication
        anchor.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        for _ in 0..<20 where activity == nil {
            try? await Task.sleep(for: .milliseconds(50))
            guard NSApp.isActive else { continue }
            do {
                adopt(try Activity.request(attributes: ClaudeActivity(), content: content(state)))
                shown = state
                lastPush = .now
            } catch { print("start failed:", error) }
        }
        anchor.orderOut(nil)
        previous?.activate()
        if activity == nil { retryAfter = .now + 30 }
        print(activity == nil ? "not started, retrying in 30s" : "started")
    }

    func adopt(_ a: Activity<ClaudeActivity>) {
        activity = a
        Task {
            for await s in a.activityStateUpdates {
                print("state", s)
                guard s == .ended || s == .dismissed else { continue }
                if activity?.id == a.id {
                    activity = nil
                    shown = nil
                    hiddenByUser = s == .dismissed
                }
                return
            }
        }
    }
}

if CommandLine.arguments.contains("--dump") {
    var t = Tracker()
    let (state, _) = t.update(SessionReader.read(), claudeSeen: false, activity: SessionReader.activity)
    for s in state.sessions { print(s.phase.rawValue, "|", s.name, "|", s.detail, "|", s.since) }
    print("working \(state.working) needsYou \(state.needsYou) done \(state.done)")
    exit(0)
}
if CommandLine.arguments.contains("--login-on") || CommandLine.arguments.contains("--login-off") {
    do {
        if CommandLine.arguments.contains("--login-on") { try SMAppService.mainApp.register() }
        else { try SMAppService.mainApp.unregister() }
    } catch { print("login item:", error) }
    print("starts at login:", SMAppService.mainApp.status == .enabled)
    exit(0)
}
if CommandLine.arguments.contains("--selftest") { exit(SelfTest.run() ? 0 : 1) }

let app = NSApplication.shared
let island = MainActor.assumeIsolated { Island() }
app.delegate = island
app.setActivationPolicy(.accessory)
app.run()
