import Foundation

struct RawSession {
    var id: String
    var name: String
    var status: String
    var waitingFor: String?
    var since: Date
    var prompted: Bool
}

enum SessionReader {
    static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
    private static var transcripts: [String: URL] = [:]

    static func read(from dir: URL = home.appendingPathComponent("sessions")) -> [RawSession] {
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { file in
            guard let data = try? Data(contentsOf: file),
                  let d = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let pid = d["pid"] as? Int, kill(pid_t(pid), 0) == 0,
                  let id = d["sessionId"] as? String,
                  let status = d["status"] as? String,
                  (d["kind"] as? String ?? "interactive") == "interactive"
            else { return nil }
            let cwd = (d["cwd"] as? String).map { ($0 as NSString).lastPathComponent }
            let ms = (d["statusUpdatedAt"] ?? d["updatedAt"]) as? Double ?? Date().timeIntervalSince1970 * 1000
            return RawSession(
                id: id,
                name: (d["name"] as? String) ?? cwd ?? "Claude",
                status: status,
                waitingFor: d["waitingFor"] as? String,
                since: Date(timeIntervalSince1970: ms / 1000),
                prompted: d["promptedAt"] != nil
            )
        }
    }

    static func activity(for id: String) -> String {
        guard let url = transcript(id), let h = try? FileHandle(forReadingFrom: url) else { return "Working" }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: size > 131_072 ? size - 131_072 : 0)
        let tail = String(decoding: (try? h.readToEnd()) ?? Data(), as: UTF8.self)
        for line in tail.split(separator: "\n").reversed() {
            guard let d = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let type = d["type"] as? String, type == "assistant" || type == "user",
                  d["isSidechain"] as? Bool != true
            else { continue }
            if type == "user" { return "Thinking" }
            guard let blocks = (d["message"] as? [String: Any])?["content"] as? [[String: Any]],
                  let last = blocks.last else { continue }
            switch last["type"] as? String {
            case "tool_use": return describe(last["name"] as? String ?? "", last["input"] as? [String: Any] ?? [:])
            case "text": return "Writing"
            default: return "Thinking"
            }
        }
        return "Thinking"
    }

    static func describe(_ tool: String, _ input: [String: Any]) -> String {
        if let text = input["description"] as? String, !text.isEmpty { return String(text.prefix(70)) }
        let file = (input["file_path"] as? String).map { ($0 as NSString).lastPathComponent } ?? ""
        switch tool {
        case "Read": return "Reading \(file)"
        case "Edit", "Write", "NotebookEdit": return "Editing \(file)"
        case "Bash": return "Running a command"
        case "WebSearch", "WebFetch": return "Searching the web"
        case "AskUserQuestion": return "Has a question for you"
        case "ExitPlanMode": return "Plan ready for review"
        default: return "Using " + (tool.components(separatedBy: "__").last ?? tool).replacingOccurrences(of: "_", with: " ")
        }
    }

    private static func transcript(_ id: String) -> URL? {
        if let hit = transcripts[id] { return hit }
        let root = home.appendingPathComponent("projects")
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        let hit = dirs.map { $0.appendingPathComponent("\(id).jsonl") }
            .first { FileManager.default.fileExists(atPath: $0.path) }
        transcripts[id] = hit
        return hit
    }
}
