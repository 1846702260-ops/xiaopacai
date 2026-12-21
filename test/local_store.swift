import Foundation
@main struct StoreCheck {
    static func main() {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let file=dir.appendingPathComponent("pacai-v2.json")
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
