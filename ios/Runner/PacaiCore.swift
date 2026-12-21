import Foundation
import SQLite3

@objc(PacaiCore) public final class PacaiCore: NSObject {
    @objc(promptFor:) public static func prompt(_ session: String) -> String {
        // Do not persist user text, secrets or memory in UserDefaults.
        NanoMuseSessionAddenda.add(session: session, tag: "structured", text: """
        当前日期为 \(NanoMuseDay.key())。仅当用户明确要求建立目标或计划时，
        在简短回复后给出一个 ```nanomuse-goal 代码块，换行写 JSON
        {"title":"目标","steps":["第一步","第二步"]}，换行用三个反引号结束。用户指定截止日期时用 due 字段，格式为 yyyy-MM-dd。
        用户明确要求记住内容时使用 nanomuse-memory 块，字段为 content。
        这些只是供用户确认的建议，不要声称已经执行。
        """, turns: 1)
        let value = NanoMuseSessionAddenda.forPrompt(session: session) ?? ""
        NanoMuseSessionAddenda.onTurnFinished(session: session)
        return value
    }

    @objc(parseReply:) public static func parseReply(_ text: String) -> NSDictionary {
        var proposals = [[String: Any]]()
        var prose = [String]()
        for part in NanoMuseFences.pieces(text) {
            switch part {
            case .prose(let content): prose.append(content)
            case .block(let kind, let raw):
                if let data = raw.data(using:.utf8),
                   let obj = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any] {
                    if kind == "goal", let goal = NanoMuseGoal.from(block: obj)?.goal {
                        var record:[String:Any] = ["kind":kind, "title":goal.title, "steps":goal.steps.map { $0.text }]
                        if let due=goal.due {record["due"]=due}
                        proposals.append(record)
                        continue
                    }
                    if kind == "memory", let note = obj["content"] as? String, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        proposals.append(["kind":kind, "title":String(note.prefix(2000))])
                        continue
                    }
                }
                prose.append("```nanomuse-\(kind)\n\(raw)\n```")
            }
        }
        return ["text": proposals.isEmpty ? text : prose.joined(separator:"\n\n"), "proposals": proposals]
    }

    @objc(deadline:) public static func deadline(_ rows: [[String:Any]]) -> NSDictionary? {
        let goals = rows.enumerated().compactMap { index, item -> NanoMuseGoal? in
            guard item["done"] as? Bool != true, let due=item["due"] as? String, let text=item["text"] as? String else {return nil}
            var goal=NanoMuseGoal(title:text)
            goal.id=String(index)
            goal.changeDue(to:due)
            return goal
        }
        guard let next=NanoMuseGoalDeadline.next(in:goals,at:Date()) else{return nil}
        return ["title":next.goal.title,"days":next.daysAway]
    }

    private static let queue = DispatchQueue(label:"pacai.v5.storage", qos:.utility)
    private static var ready = false
    private static var db: OpaquePointer?
    private static func execute(_ statement:String) -> Bool {
        sqlite3_exec(db, statement, nil, nil, nil) == SQLITE_OK
    }
    private static func write(_ value:String) -> Bool {
        var stmt:OpaquePointer?
        guard sqlite3_prepare_v2(db,"INSERT OR REPLACE INTO state(id,json) VALUES(1,?)",-1,&stmt,nil) == SQLITE_OK else {return false}
        defer { sqlite3_finalize(stmt) }
        return value.withCString { ptr in
            sqlite3_bind_text(stmt,1,ptr,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self)) == SQLITE_OK && sqlite3_step(stmt) == SQLITE_DONE
        }
    }
    @objc(restore:completion:) public static func restore(_ path:String, completion:@escaping (String?)->Void) {
        queue.async {
            let json=read(path)
            ready = json != nil
            DispatchQueue.main.async {completion(json)}
        }
    }
    private static func read(_ path:String) -> String? {
        let fm = FileManager.default
        let file = URL(fileURLWithPath:path).deletingLastPathComponent().appendingPathComponent("pacai-v5.sqlite")
        if db == nil {
            guard sqlite3_open(file.path,&db) == SQLITE_OK else {sqlite3_close(db);db=nil;return nil}
        }
        #if os(iOS)
        guard (try? fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:file.path)) != nil else {return nil}
        #endif
        guard execute("CREATE TABLE IF NOT EXISTS state(id INTEGER PRIMARY KEY,json TEXT NOT NULL)") else {return nil}
        var stmt:OpaquePointer?
        guard sqlite3_prepare_v2(db,"SELECT json FROM state WHERE id=1",-1,&stmt,nil) == SQLITE_OK else{return nil}
        defer {sqlite3_finalize(stmt)}
        let rc=sqlite3_step(stmt)
        if rc == SQLITE_ROW, let ptr=sqlite3_column_text(stmt,0) {
            let text=String(cString:ptr)
            return valid(text) ? text:nil
        }
        guard rc == SQLITE_DONE else{return nil}
        let old = fm.fileExists(atPath:path) ? try? String(contentsOfFile:path,encoding:.utf8) : "{}"
        guard let value=old, valid(value), write(value) else{return nil}
        return value
    }
    private static func valid(_ text:String) -> Bool {
        guard let obj = (try? JSONSerialization.jsonObject(with:Data(text.utf8))) as? [String:Any] else{return false}
        return obj["history"] == nil || obj["history"] is [[String:Any]]
    }
    @objc(save:completion:) public static func save(_ text:String, completion:@escaping (Bool)->Void){
        queue.async {
            let ok=ready && write(text)
            DispatchQueue.main.async {completion(ok)}
        }
    }
}
