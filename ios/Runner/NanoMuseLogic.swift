// nanoMuse contributors, GPL-3.0-or-later. See NOTICE and tool/extract_core.py.
import Foundation
enum NanoMuseDay {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(_ date: Date = Date()) -> String { formatter.string(from: date) }

    static func date(_ key: String) -> Date? { formatter.date(from: key) }

    static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// "HH:mm", zero-padded.
    static func clock(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute)
    }

    /// "08:30" → (8, 30); nil when it is not a time of day.
    static func parseClock(_ text: String?) -> (hour: Int, minute: Int)? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), (0...23).contains(h), (0...59).contains(m) else { return nil }
        return (h, m)
    }
}
enum NanoMuseFences {
    static let prefix = "```nanomuse-"

    static func contains(_ text: String, kind: String? = nil) -> Bool {
        if let kind { return text.contains("```nanomuse-\(kind)") }
        return text.contains(prefix)
    }

    /// Every block of `kind`, in order, as raw text.
    static func blocks(_ kind: String, in text: String?) -> [String] {
        guard let text, text.contains("```nanomuse-\(kind)") else { return [] }
        let pattern = "```nanomuse-\(NSRegularExpression.escapedPattern(for: kind))[ \\t]*\\r?\\n([\\s\\S]*?)```"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard match.numberOfRanges > 1 else { return nil }
            return ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// The last block of `kind` as a JSON object, or nil.
    static func lastObject(_ kind: String, in text: String?) -> [String: Any]? {
        for raw in blocks(kind, in: text).reversed() {
            if let data = raw.data(using: .utf8),
               let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                return object
            }
        }
        return nil
    }

    /// Every block of `kind` as JSON objects, in order (bad ones skipped).
    static func objects(_ kind: String, in text: String?) -> [[String: Any]] {
        blocks(kind, in: text).compactMap { raw in
            guard let data = raw.data(using: .utf8) else { return nil }
            return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        }
    }

    /// A block as the agent writes it.
    static func fence(_ kind: String, _ object: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        let json = String(data: data, encoding: .utf8) ?? "{}"
        return "```nanomuse-\(kind)\n\(json)\n```"
    }

    /// The text with every ```nanomuse-…``` block removed.
    static func strip(_ text: String) -> String {
        guard text.contains(prefix) else { return text }
        guard let regex = try? NSRegularExpression(pattern: "```nanomuse-[a-z-]+[ \\t]*\\r?\\n[\\s\\S]*?```[ \\t]*\\r?\\n?") else { return text }
        let ns = text as NSString
        return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The text split into prose and blocks, in order, for rendering.
    enum Piece: Equatable {
        case prose(String)
        case block(kind: String, json: String)
    }

    static func pieces(_ text: String) -> [Piece] {
        guard text.contains(prefix),
              let regex = try? NSRegularExpression(pattern: "```nanomuse-([a-z-]+)[ \\t]*\\r?\\n([\\s\\S]*?)```") else {
            return [.prose(text)]
        }
        var out: [Piece] = []
        let ns = text as NSString
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let before = ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !before.isEmpty { out.append(.prose(before)) }
            out.append(.block(kind: ns.substring(with: match.range(at: 1)), json: ns.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)))
            cursor = match.range.location + match.range.length
        }
        let tail = ns.substring(from: cursor).trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { out.append(.prose(tail)) }
        return out
    }
}

// MARK: - Session addenda

/// Short system-prompt additions bound to one session for a few turns: the
/// goal-creation instructions, the first conversation's phase, and the
/// like. Kept in UserDefaults so an app restart mid-flow keeps the thread.
/// A draft id is rebound to the real session id when the first message
/// lands (`rebind`).
enum NanoMuseSessionAddenda {
    private static let key = "nanomuse.addenda"

    struct Entry: Codable, Equatable {
        var tag: String
        var text: String
        /// Turns left; nil = until removed.
        var turns: Int?
    }

    private static func all() -> [String: [Entry]] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let map = try? JSONDecoder().decode([String: [Entry]].self, from: data) else { return [:] }
        return map
    }

    private static func save(_ map: [String: [Entry]]) {
        let trimmed = map.filter { !$0.value.isEmpty }
        if trimmed.isEmpty {
            UserDefaults.standard.removeObject(forKey: key)
        } else if let data = try? JSONEncoder().encode(trimmed) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func add(session: String, tag: String, text: String, turns: Int?) {
        var map = all()
        var list = map[session] ?? []
        list.removeAll { $0.tag == tag }
        list.append(Entry(tag: tag, text: text, turns: turns))
        map[session] = list
        save(map)
    }

    static func remove(session: String, tag: String) {
        var map = all()
        map[session]?.removeAll { $0.tag == tag }
        save(map)
    }

    static func has(session: String, tag: String) -> Bool {
        all()[session]?.contains { $0.tag == tag } ?? false
    }

    /// What goes under the system prompt for this session, or nil.
    static func forPrompt(session: String) -> String? {
        let list = all()[session] ?? []
        guard !list.isEmpty else { return nil }
        return list.map(\.text).joined(separator: "\n\n")
    }

    /// A turn finished: count it down; entries at zero go.
    static func onTurnFinished(session: String) {
        var map = all()
        guard var list = map[session] else { return }
        list = list.compactMap { entry in
            guard let turns = entry.turns else { return entry }
            var next = entry
            next.turns = turns - 1
            return turns - 1 <= 0 ? nil : next
        }
        map[session] = list
        save(map)
    }

    /// The draft became a real session.
    static func rebind(from draft: String, to real: String) {
        guard draft != real else { return }
        var map = all()
        guard let list = map.removeValue(forKey: draft) else { return }
        map[real] = (map[real] ?? []) + list
        save(map)
    }
}
enum NanoMuseGoalCategory: String, Codable, CaseIterable, Identifiable {
    case health, relationships, finance, career, interests, productivity, other
    var id: String { rawValue }

    static func from(_ key: String?) -> NanoMuseGoalCategory {
        NanoMuseGoalCategory(rawValue: (key ?? "").lowercased()) ?? .other
    }
}
enum NanoMuseGoalStatus: String, Codable { case active, paused, done }

struct NanoMuseGoalStep: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var text: String
    var done: Bool = false
}

struct NanoMuseGoal: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var why: String = ""
    var category: NanoMuseGoalCategory = .other
    /// 0 = a daily check at `checkHour:checkMinute`; otherwise every N hours.
    var checkEveryHours: Int = 0
    var checkHour: Int = 9
    var checkMinute: Int = 0
    var steps: [NanoMuseGoalStep] = []
    var progress: Int = 0
    var status: NanoMuseGoalStatus = .active
    var sessionId: String? = nil
    var routineId: String? = nil
    /// Local calendar dates travel with the account's goal file, including its Feed choices.
    var due: String? = nil
    var sourceSessionId: String? = nil
    var scheduledChecks: Bool? = nil
    var hasScheduledChecks: Bool { scheduledChecks ?? true }
    var dismissedDeadline: String? = nil
    var deadlineSnoozedUntil: String? = nil
    var lastNote: String? = nil
    var lastCheckedAt: Date? = nil
    var createdAt: Date = Date()
    var updatedAt: Date = Date()


    /// A goal from a `nanomuse-goal` block; nil when there is no usable title.
    static func from(block o: [String: Any]) -> (goal: NanoMuseGoal, firstCheck: String)? {
        let title = (o["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let everyRaw = (o["check_every_hours"] as? NSNumber)?.intValue ?? Int(o["check_every_hours"] as? String ?? "") ?? 0
        let every = min(max(everyRaw, 0), 24 * 7)
        let time = NanoMuseDay.parseClock(o["check_time"] as? String) ?? parseLooseTime(o["check_time"] as? String) ?? (9, 0)
        let steps = ((o["steps"] as? [Any]) ?? []).compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(6)
            .map { NanoMuseGoalStep(text: $0) }
        var goal = NanoMuseGoal(title: String(title.prefix(60)))
        goal.why = (o["why"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        goal.category = .from(o["category"] as? String)
        goal.scheduledChecks = o["scheduled_checks"] as? Bool
        goal.checkEveryHours = every
        goal.checkHour = time.hour
        goal.checkMinute = time.minute
        goal.steps = Array(steps)
        goal.changeDue(to: o["due"] as? String)
        let first = (o["first_check"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return (goal, first)
    }

    /// "9:00", "at 18:30" → the time inside.
    private static func parseLooseTime(_ s: String?) -> (hour: Int, minute: Int)? {
        guard let s, let regex = try? NSRegularExpression(pattern: "(\\d{1,2}):(\\d{2})") else { return nil }
        let ns = s as NSString
        guard let m = regex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)),
              let h = Int(ns.substring(with: m.range(at: 1))), let min = Int(ns.substring(with: m.range(at: 2))) else { return nil }
        return (Swift.min(Swift.max(h, 0), 23), Swift.min(Swift.max(min, 0), 59))
    }
}

// Local, date-only goal deadlines. The Feed can show these without a model or a background wake.
import Foundation

struct NanoMuseGoalDeadline {
    enum Response { case snooze(until: String), hide, completeStep(String) }

    let goal: NanoMuseGoal
    let due: Date
    let daysAway: Int

    static let preference = "nanomuse.feed.goal_deadlines"
    static let notifyPreference = "nanomuse.feed.deadline_notifications"

    /// This preference never grants the operating system's notification permission.
    static func notificationsEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: notifyPreference) as? Bool ?? true
    }

    struct Notice: Equatable {
        let goalID: String
        let due: String
        let day: String
        let at: Date
    }

    /// Schedule only the next 09:00 deadline. Never replay a missed morning or stack notices.
    static func nextNotice(
        in goals: [NanoMuseGoal], at now: Date, zone: TimeZone = .current,
        excluding protectedSessions: Set<String>, checkedGoals: Set<String>
    ) -> Notice? {
        let calendar = calendar(in: zone)
        return goals.compactMap { goal -> Notice? in
            guard goal.canShowDeadline(excluding: protectedSessions),
                  !goal.hasActiveChecks(in: checkedGoals),
                  let due = goal.due, let date = Self.date(due, in: zone) else { return nil }
            let day = max(due, goal.deadlineSnoozedUntil ?? due)
            guard let local = Self.date(day, in: zone),
                  let age = calendar.dateComponents([.day], from: date, to: local).day, age <= 7,
                  let at = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: local), at > now else { return nil }
            return Notice(goalID: goal.id, due: due, day: day, at: at)
        }.min { ($0.at, $0.due, $0.goalID) < ($1.at, $1.due, $1.goalID) }
    }

    private static func calendar(in zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func key(_ date: Date, in zone: TimeZone = .current) -> String {
        let parts = calendar(in: zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// Reject invalid dates instead of rolling a February deadline into March.
    static func date(_ key: String?, in zone: TimeZone = .current) -> Date? {
        guard let key, key.utf8.count == 10 else { return nil }
        let parts = key.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let year = Int(parts[0]), year > 0,
              let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        let calendar = calendar(in: zone)
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
              Self.key(date, in: zone) == key else { return nil }
        return date
    }

    static func tomorrow(after now: Date, in zone: TimeZone = .current) -> String {
        let calendar = calendar(in: zone)
        return key(calendar.date(byAdding: .day, value: 1, to: now)!, in: zone)
    }

    /// Today first, then the most recently missed deadline, then tomorrow.
    static func next(
        in goals: [NanoMuseGoal], at now: Date, zone: TimeZone = .current,
        excluding protectedSessions: Set<String> = []
    ) -> Self? {
        let calendar = calendar(in: zone)
        let start = calendar.startOfDay(for: now)
        let today = key(now, in: zone)
        return goals.compactMap { goal -> Self? in
            guard goal.canShowDeadline(excluding: protectedSessions),
                  let due = date(goal.due, in: zone), goal.deadlineSnoozedUntil.map({ $0 <= today }) ?? true,
                  let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: due)).day,
                  (-7...1).contains(days) else { return nil }
            return Self(goal: goal, due: due, daysAway: days)
        }.min {
            func rank(_ days: Int) -> Int { days == 1 ? 8 : -days }
            let lhs = rank($0.daysAway), rhs = rank($1.daysAway)
            return lhs == rhs ? $0.goal.id < $1.goal.id : lhs < rhs
        }
    }
}

extension NanoMuseGoal {
    /// Once set up, Settings can disable or delete a routine independently of its goal.
    /// Before a new goal's routine exists, respect the choice made during creation.
    func hasActiveChecks(in checkedGoals: Set<String>) -> Bool {
        checkedGoals.contains(id) || (routineId == nil && hasScheduledChecks)
    }

    func canShowDeadline(excluding protectedSessions: Set<String>) -> Bool {
        status == .active && due != nil && dismissedDeadline != due && !usesProtectedSession(in: protectedSessions)
            && (steps.isEmpty || steps.contains(where: { !$0.done }))
    }

    func usesProtectedSession(in ids: Set<String>) -> Bool {
        (sessionId.map(ids.contains) ?? false) || (sourceSessionId.map(ids.contains) ?? false)
    }

    mutating func changeDue(to value: String?) {
        guard value != due, value == nil || NanoMuseGoalDeadline.date(value) != nil else { return }
        due = value
        dismissedDeadline = nil
        deadlineSnoozedUntil = nil
    }

    /// An old card must never change a new deadline or mark a different step done.
    mutating func respond(to card: NanoMuseGoalDeadline, with response: NanoMuseGoalDeadline.Response) -> Bool {
        guard id == card.goal.id, status == .active, let due, due == card.goal.due,
              dismissedDeadline != due, deadlineSnoozedUntil == card.goal.deadlineSnoozedUntil else { return false }
        switch response {
        case .snooze(let until):
            deadlineSnoozedUntil = until
        case .hide:
            dismissedDeadline = due
        case .completeStep(let id):
            guard let index = steps.firstIndex(where: { !$0.done }), steps[index].id == id else { return false }
            steps[index].done = true
        }
        return true
    }
}

// Shared upstream display filters for imported text.
enum NanoMuseDisplay {
    static func stripAttachmentMarkers(_ s: String) -> String {
        let patterns = [
            #"\[attached [A-Za-z]+:[^\]]*\]"#,
            #"\[image omitted to save context[^\]]*\]"#,
        ]
        var out = s
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p) {
                let range = NSRange(out.startIndex..., in: out)
                out = re.stringByReplacingMatches(in: out, range: range, withTemplate: "")
            }
        }
        // Collapse blank lines left behind and trim surrounding whitespace.
        let lines = out.components(separatedBy: "\n")
        var cleaned: [String] = []
        var lastBlank = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let blank = trimmed.isEmpty
            if blank && lastBlank { continue }
            cleaned.append(line)
            lastBlank = blank
        }
        return cleaned.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func stripSystemReminders(_ text: String) -> String {
        guard text.contains("<system-reminder>") else { return text }
        let pattern = "<system-reminder>[\\s\\S]*?</system-reminder>"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        let stripped = regex.stringByReplacingMatches(
            in: text, range: NSRange(location: 0, length: ns.length), withTemplate: ""
        )
        return stripped
    }
}
