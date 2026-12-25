import Foundation

enum Demo {
    static func sessions(at t: TimeInterval, began: Date) -> [RawSession] {
        func s(_ id: String, _ name: String, _ status: String, _ waiting: String? = nil) -> RawSession {
            .init(id: id, name: name, status: status, waitingFor: waiting, since: began, prompted: true)
        }
        switch t {
        case ..<12: return [s("a", "Demo A", "busy")]
        case ..<24: return [s("a", "Demo A", "busy"), s("b", "Demo B", "busy")]
        case ..<36: return [s("a", "Demo A", "waiting", "permission prompt"), s("b", "Demo B", "busy")]
        default: return [s("a", "Demo A", "idle"), s("b", "Demo B", "idle")]
        }
    }

    static func activity(_ id: String) -> String { id == "a" ? "Running the test suite" : "Thinking" }
}
