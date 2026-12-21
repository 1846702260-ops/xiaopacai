import Foundation
import SQLite3
@main struct StoreCheck {
    static func main() {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let file=dir.appendingPathComponent("pacai-v2.json")
        let source=dir.appendingPathComponent("minis.db")
        let suite=UUID().uuidString
        let defaults=UserDefaults(suiteName:suite)!
        var db:OpaquePointer?
        precondition(sqlite3_open(source.path,&db)==SQLITE_OK)
        let fixture="""
        CREATE TABLE sessions(id TEXT,title TEXT,updated_at INTEGER);
        CREATE TABLE messages(session_id TEXT,id TEXT,role TEXT,parts_json TEXT,sort_order INTEGER,created_at INTEGER);
        INSERT INTO sessions VALUES('a','one',1),('b','locked',2);
        INSERT INTO messages VALUES('a','q','user','[{"type":"text","value":"你好<system-reminder>hidden</system-reminder>"}]',1,10),
        ('a','a','assistant','[{"type":"text","value":"收到"},{"type":"toolUse","value":"hidden"}]',2,20),
        ('b','b','user','[{"type":"text","value":"locked"}]',1,10);
        """
        precondition(sqlite3_exec(db,fixture,nil,nil,nil)==SQLITE_OK)
        sqlite3_close(db)
        defaults.set(try! JSONEncoder().encode(["b"]),forKey:"faceIDProtectionLockedSessionIds")
        func read(_ id:String?)->NSDictionary{PacaiCore.legacyRows(source,session:id,defaults:defaults)}
        precondition((read(nil)["rows"] as? [[String:String]])?.count == 1)
        let records=read("a")["rows"] as! [[String:String]]
        precondition(records.map{$0["content"]!} == ["你好","收到"])
        precondition(read("b")["rows"] == nil)
        defaults.set(true,forKey:"faceIDAppLockEnabled")
        precondition(read("a")["rows"] == nil)
        defaults.removePersistentDomain(forName:suite)
        let seed = #"{"history":[{"items":[{"role":"user","content":"测试"}]}]}"#
        let changed = #"{"history":[],"petName":"小趴菜"}"#
        try! seed.write(to:file,atomically:true,encoding:.utf8)
        let task=NanoMuseFences.fence("goal",["title":"计划","steps":["走路"],"due":"2030-02-11"])
        let result=PacaiCore.parseReply(task)
        let cards=result["proposals"] as! [[String:Any]]
        precondition(cards[0]["due"] as? String == "2030-02-11")
        precondition(PacaiCore.prompt(UUID().uuidString).contains("nanomuse-goal"))
        PacaiCore.restore(file.path) { value in
            precondition(value == seed)
            PacaiCore.save(changed){ ok in
                precondition(ok)
                PacaiCore.restore(file.path){ saved in
                    precondition(saved == changed)
                    let original=try! String(contentsOf:file,encoding:.utf8)
                    precondition(original==seed)
                    try? FileManager.default.removeItem(at:dir)
                    print("PASS SQLite migration, readback, legacy retention, goal and session bridge")
                    exit(0)
                }
            }
        }
        dispatchMain()
    }
}
