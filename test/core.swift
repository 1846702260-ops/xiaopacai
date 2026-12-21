import Foundation

@main struct Verify {
    static func main(){
        let text = NanoMuseFences.fence("goal",["title":"跑步","steps":["穿鞋","热身","跑步"],"check_time":"08:30"])
        let goal = NanoMuseGoal.from(block:NanoMuseFences.lastObject("goal",in:text)!)!.goal
        precondition(goal.steps.count == 3 && goal.checkHour == 8 && goal.checkMinute == 30)
        precondition(NanoMuseGoal.from(block:["title":" "]) == nil)
        precondition(NanoMuseFences.strip("ok\n"+text) == "ok")
        precondition(NanoMuseGoalDeadline.date("2026-02-29") == nil)
        var today = goal
        today.changeDue(to: NanoMuseGoalDeadline.key(Date()))
        precondition(NanoMuseGoalDeadline.next(in: [today], at: Date())?.daysAway == 0)
        let key = UUID().uuidString
        NanoMuseSessionAddenda.add(session:key,tag:"test",text:"测试",turns:1)
        precondition(NanoMuseSessionAddenda.forPrompt(session:key) == "测试")
        NanoMuseSessionAddenda.onTurnFinished(session:key)
        precondition(NanoMuseSessionAddenda.forPrompt(session:key) == nil)
    }
}
