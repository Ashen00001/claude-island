import ActivityKit
import Foundation

enum Phase: String, Codable, Hashable {
    case working, needsYou, done, idle
}

struct SessionInfo: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var phase: Phase
    var detail: String
    var since: Date
}

struct ClaudeActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var sessions: [SessionInfo]
        var working: Int
        var needsYou: Int
        var done: Int

        var lead: SessionInfo? { sessions.first }
        var phase: Phase { lead?.phase ?? .idle }
    }
}
