import Darwin
import Foundation

@main
struct AgendaChecks {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int,
                  second: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day,
                                               hour: hour, minute: minute, second: second))!
        }
        let now = date(2026, 12, 31, 14, 10, second: 25)
        var passed = 0
        var failed: [String] = []
        func check(_ condition: Bool, _ description: String) {
            if condition { passed += 1 } else { failed.append(description) }
        }
        func parse(_ text: String) -> Capture {
            Agenda.parse(text, now: now, calendar: calendar)
        }
        func expect(_ text: String, _ title: String, _ due: Date?, from reference: Date? = nil) {
            let capture = Agenda.parse(text, now: reference ?? now, calendar: calendar)
            check(capture.title == title && capture.due == due && capture.issue == nil,
                  "输入「\(text)」的预期标题或时间有差异（实际标题「\(capture.title)」）")
        }

        let afternoon = date(2026, 12, 3, 16, 41)
        expect("5点开会", "开会", date(2026, 12, 3, 17, 0), from: afternoon)
        expect("五点半开会", "开会", date(2026, 12, 3, 17, 30), from: afternoon)
        expect("５點一刻开会", "开会", date(2026, 12, 3, 17, 15), from: afternoon)
        expect("4点开会", "开会", date(2026, 12, 4, 4, 0), from: afternoon)
        expect("十二点开会", "开会", date(2026, 12, 4, 0, 0), from: afternoon)
        expect("十二点半午餐", "午餐", date(2026, 12, 3, 12, 30), from: date(2026, 12, 3, 11, 35))
        expect("5点开会", "开会", date(2026, 12, 3, 5, 0), from: date(2026, 12, 3, 4, 41))
        expect("十一点开会", "开会", date(2027, 1, 1, 11, 0), from: date(2026, 12, 31, 23, 10))
        expect("四点四十一分开会", "开会", date(2026, 12, 3, 16, 41), from: date(2026, 12, 3, 16, 41, second: 50))
        expect("早上5点开会", "开会", date(2026, 12, 4, 5, 0), from: afternoon)
        expect("明天5点开会", "开会", date(2026, 12, 4, 5, 0), from: afternoon)
        expect("今天5点开会", "开会", date(2026, 12, 3, 5, 0), from: afternoon)
        expect("05:00 开会", "开会", date(2026, 12, 4, 5, 0), from: afternoon)
        expect("０５点开会", "开会", date(2026, 12, 4, 5, 0), from: afternoon)
        expect("17:00 开会", "开会", date(2026, 12, 3, 17, 0), from: afternoon)
        expect("Meet at 5", "Meet", date(2026, 12, 3, 17, 0), from: afternoon)
        expect("At 5, meet Sam", "meet Sam", date(2026, 12, 3, 17, 0), from: afternoon)
        expect("Meet at 5 AM", "Meet", date(2026, 12, 4, 5, 0), from: afternoon)
        expect("Meet at 5 PM", "Meet", date(2026, 12, 3, 17, 0), from: afternoon)
        expect("Follow up 两周后 at noon", "Follow up", date(2027, 1, 14, 12, 0))
        expect("3天后 at 3pm 写 V2", "写 V2", date(2027, 1, 3, 15, 0))
        expect("今晚12点交稿", "交稿", date(2027, 1, 1, 0, 0))
        expect("明晚十二点半交稿", "交稿", date(2027, 1, 2, 0, 30))
        expect("Deliver tonight at midnight", "Deliver", date(2027, 1, 1, 0, 0))
        expect("Deliver tonight at 12 AM", "Deliver", date(2027, 1, 1, 0, 0))
        expect("九点整理文件", "整理文件", date(2026, 12, 31, 21, 0))
        expect("下午三点整开会", "开会", date(2026, 12, 31, 15, 0))
        expect("再过２个星期，上午九点整理周报", "整理周报", date(2027, 1, 14, 9, 0))
        expect("两天后上午九点整理纪要", "整理纪要", date(2027, 1, 2, 9, 0))
        expect("三周后下午三点复盘", "复盘", date(2027, 1, 21, 15, 0))
        expect("再过２个星期，周报", "再过２个星期，周报", nil)
        expect("下下周三下午五点，回电", "回电", date(2027, 1, 13, 17, 0))
        expect("Review in two weeks at 3 pm", "Review", date(2027, 1, 14, 15, 0))
        expect("Call two weeks from now at noon", "Call", date(2027, 1, 14, 12, 0))
        expect("回电，两天后", "回电，两天后", nil)
        expect("In two weeks, check the draft", "In two weeks, check the draft", nil)
        expect("再过半小时提醒我喝水", "喝水", date(2026, 12, 31, 14, 40, second: 25))
        expect("一刻钟以后提醒我休息", "休息", date(2026, 12, 31, 14, 25, second: 25))
        expect("Call in a quarter of an hour", "Call", date(2026, 12, 31, 14, 25, second: 25))
        expect("Send draft in an hour and a half", "Send draft", date(2026, 12, 31, 15, 40, second: 25))
        expect("Follow up in 1h30m", "Follow up", date(2026, 12, 31, 15, 40, second: 25))
        expect("Follow up one hour and thirty minutes from now", "Follow up", date(2026, 12, 31, 15, 40, second: 25))
        expect("Follow up an hour and a half from now", "Follow up", date(2026, 12, 31, 15, 40, second: 25))
        expect("Follow up in an hour and a half from now", "Follow up", date(2026, 12, 31, 15, 40, second: 25))
        expect("An hour and a half of reading", "An hour and a half of reading", nil)
        expect("Stretch 30 minutes from now", "Stretch", date(2026, 12, 31, 14, 40, second: 25))
        expect("Meet in two days at 3 PM", "Meet", date(2027, 1, 2, 15, 0))
        expect("Plan two days from now at noon", "Plan", date(2027, 1, 2, 12, 0))
        expect("Call at 3 tomorrow afternoon", "Call", date(2027, 1, 1, 15, 0))
        expect("Call at 3 pm tomorrow afternoon", "Call", date(2027, 1, 1, 15, 0))
        expect("Prepare the morning report at 4 pm", "Prepare the morning report", date(2026, 12, 31, 16, 0))
        expect("Meeting tomorrow at 3 pm", "Meeting", date(2027, 1, 1, 15, 0))
        expect("Remind me to stretch in 30 minutes", "stretch", date(2026, 12, 31, 14, 40, second: 25))
        expect("Call Sam on Friday at noon", "Call Sam", date(2027, 1, 1, 12, 0))
        expect("Meeting tomorrow", "Meeting tomorrow", nil)
        expect("3:30PM check the draft", "check the draft", date(2026, 12, 31, 15, 30))
        expect("At 15:00, send the email", "send the email", date(2026, 12, 31, 15, 0))
        expect("on next Monday at 12 a.m. call Lee", "call Lee", date(2027, 1, 4, 0, 0))
        expect("Call at midnight on Tue.", "Call", date(2027, 1, 5, 0, 0))
        expect("THURSDAY at 9 AM, stand-up", "stand-up", date(2027, 1, 7, 9, 0))
        expect("Today at 12 PM make lunch", "make lunch", date(2026, 12, 31, 12, 0))
        expect("tomorrow morning at 8, Breakfast", "Breakfast", date(2027, 1, 1, 8, 0))
        expect("this morning at 8, Breakfast", "Breakfast", date(2026, 12, 31, 8, 0))
        expect("Meet tonight at 7", "Meet", date(2026, 12, 31, 19, 0))
        expect("Submit on February 29th at 11:00", "Submit", date(2028, 2, 29, 11, 0))
        expect("Send draft on Jan 2, 2027 at 4 PM", "Send draft", date(2027, 1, 2, 16, 0))
        expect("Review on 2nd of January 2027 at noon", "Review", date(2027, 1, 2, 12, 0))
        expect("Review on 2027-01-04 at 15:30", "Review", date(2027, 1, 4, 15, 30))
        expect("Send the draft in an hour", "Send the draft", date(2026, 12, 31, 15, 10, second: 25))
        expect("In two hours and 15 minutes, call Sam", "call Sam", date(2026, 12, 31, 16, 25, second: 25))
        expect("Please remind me in half an hour to stretch", "stretch", date(2026, 12, 31, 14, 40, second: 25))
        expect("day after  tomorrow at midnight, submit", "submit", date(2027, 1, 2, 0, 0))
        expect("明天 15:00 meeting", "meeting", date(2027, 1, 1, 15, 0))
        expect("明天 at 3pm 开会", "开会", date(2027, 1, 1, 15, 0))
        expect("Friday 下午三点 check-in", "check-in", date(2027, 1, 1, 15, 0))
        expect("🗓️ Review on Friday at 4 pm", "🗓️ Review", date(2027, 1, 1, 16, 0))
        expect("Buy 3 apples", "Buy 3 apples", nil)
        expect("Version 2.3pm test", "Version 2.3pm test", nil)
        expect("Compare 3pmx and 2amps", "Compare 3pmx and 2amps", nil)
        expect("Review Friday's notes at 3 pm", "Review Friday's notes", date(2026, 12, 31, 15, 0))
        for text in [
            "Deliver tonight at 12 PM",
            "交稿 1.5天后下午3点",
            "Call 2.5 weeks from now at 2:00",
            "Review in -2 weeks at 9 pm",
            "Review -2 weeks from now at 9 pm",
            "-2天后上午十点复盘",
            "交稿，一百三十天后下午三点",
            "交稿 10天后或15天后下午3点",
            "Meet in 9999999999 weeks at 3 pm",
            "Review between 2 and 4 pm",
            "Review 3 to 5 pm",
            "Meeting at 3 pm or 4 pm",
            "Call on Friday or Saturday at 4 pm",
            "Review at 13 pm",
            "Review tomorrow at 3:75 PM",
            "Review tomorrow at 25:00",
            "Review tomorrow at 3",
            "Look at 5 sketches",
            "Bid at 5.5",
            "Meet at 5 or 6",
            "Call on Feb 30 at noon",
            "Call next week at 2pm",
            "Test in 0 minutes",
            "Test in 35791394 hours and a half",
            "Test in 999999999999999999999999 hours",
            "Remind me tomorrow at 4 pm",
            "Call tomorrow in 15 mins",
        ] {
            check(parse(text).issue != nil, "Ambiguous or invalid time: \(text)")
        }
        expect("15:00 开会", "开会", date(2026, 12, 31, 15, 0))
        expect("17:30工作", "工作", date(2026, 12, 31, 17, 30))
        expect("　今天 下午3点半，开会　", "开会", date(2026, 12, 31, 15, 30))
        expect("下午三点半开会", "开会", date(2026, 12, 31, 15, 30))
        expect("下午三点一对一沟通", "一对一沟通", date(2026, 12, 31, 15, 0))
        expect("明天上午十点十五分复盘", "复盘", date(2027, 1, 1, 10, 15))
        expect("明天 上午9点工作", "工作", date(2027, 1, 1, 9, 0))
        expect("后天下午2点15分，工作", "工作", date(2027, 1, 2, 14, 15))
        expect("明早８：０５开会", "开会", date(2027, 1, 1, 8, 5))
        expect("１５：３０，工作", "工作", date(2026, 12, 31, 15, 30))
        expect("00:01 开会", "开会", date(2027, 1, 1, 0, 1))
        expect("9:30开会", "开会", date(2027, 1, 1, 9, 30))
        expect("今天 09:00 工作", "工作", date(2026, 12, 31, 9, 0))
        expect("14:10 开会", "开会", date(2026, 12, 31, 14, 10))
        expect("　开会　", "开会", nil)
        expect("确认 15:00 的会议", "确认会议", date(2026, 12, 31, 15, 0))
        expect("开会，明天下午三点", "开会", date(2027, 1, 1, 15, 0))
        expect("提醒我明天下午三点开会", "开会", date(2027, 1, 1, 15, 0))
        expect("明天下午开会，三点开始", "开会，开始", date(2027, 1, 1, 15, 0))
        expect("先在明天 09:30 和同事核对报价", "先和同事核对报价", date(2027, 1, 1, 9, 30))
        expect("带  A 稿明早八点去评审", "带  A 稿去评审", date(2027, 1, 1, 8, 0))
        expect("Review 15:00 proposal", "Review proposal", date(2026, 12, 31, 15, 0))
        expect("下周三三点回电", "回电", date(2027, 1, 6, 3, 0))
        expect("同客户开会下星期一上午九点零五分", "同客户开会", date(2027, 1, 4, 9, 5))
        expect("开会定在今晚八点一刻", "开会", date(2026, 12, 31, 20, 15))
        expect("提案 12/31 23:00", "提案", date(2026, 12, 31, 23, 0))
        expect("交报价 2027-01-02 11:00", "交报价", date(2027, 1, 2, 11, 0))
        expect("2027/01/02 上午九点核对清单", "核对清单", date(2027, 1, 2, 9, 0))
        expect("半小时后提醒我喝水", "喝水", date(2026, 12, 31, 14, 40, second: 25))
        expect("請交稿，十五分钟后", "請交稿", date(2026, 12, 31, 14, 25, second: 25))
        expect("喝水安排在一个半小时后", "喝水", date(2026, 12, 31, 15, 40, second: 25))
        expect("一小时二十分钟后打电话", "打电话", date(2026, 12, 31, 15, 30, second: 25))
        expect("十分钟后天气转晴", "天气转晴", date(2026, 12, 31, 14, 20, second: 25))
        expect("写一点代码", "写一点代码", nil)
        expect("封面改大一点", "封面改大一点", nil)
        expect("一点建议", "一点建议", nil)
        expect("整理三个重点", "整理三个重点", nil)
        expect("明天下午开会", "明天下午开会", nil)
        expect("整理版本 2.3.1 的需求", "整理版本 2.3.1 的需求", nil)
        expect("Review 方案 #23", "Review 方案 #23", nil)
        for text in ["会议 9:00 到 11:00", "讨论时间是下午三到五点", "十分钟后或半小时后交稿", "下周一或周三九点开会", "周末下午三点约饭", "交报价 2027-02-30 11:00", "资料 14:70", "提醒我明天下午三点", "请在明天 9:00 提醒我"] {
            check(parse(text).issue != nil, "需要用户确认「\(text)」的时间或名称")
        }
        expect("周五 15:00 开会", "开会", date(2027, 1, 1, 15, 0))
        expect("12月3日 9:00 开会", "开会", date(2027, 12, 3, 9, 0))
        expect("下周一上午九点复盘", "复盘", date(2027, 1, 4, 9, 0))
        expect("2月29日9:00 开会", "开会", date(2028, 2, 29, 9, 0))
        check(parse("2月30日 9:00 例会").issue != nil, "非法日期不得被悄悄改期")
        let leapDay = Agenda.parse("明早八点开会", now: date(2028, 2, 28, 23, 59), calendar: calendar)
        check(leapDay.due == date(2028, 2, 29, 8, 0), "闰年的明早应进入二月二十九日")
        let monthEnd = Agenda.parse("后天 00:00 工作", now: date(2026, 2, 28, 23, 59), calendar: calendar)
        check(monthEnd.due == date(2026, 3, 2, 0, 0), "平年二月月底跨到三月")
        let beforeMidnight = Agenda.parse("00:00 开会", now: date(2026, 12, 31, 23, 59), calendar: calendar)
        check(beforeMidnight.due == date(2027, 1, 1, 0, 0), "午夜前一分钟输入零点应跨年")
        check(parse("15:00").issue != nil, "只有时间而无标题时需要反馈")
        check(parse("明天下午3点半").issue != nil, "中文时刻缺少标题时需要反馈")
        for text in ["24:00 开会", "16:60 工作", "15点80分 开会", "14:300 开会", "9: 开会"] {
            check(parse(text).issue != nil && parse(text).due == nil, "无效时刻「\(text)」需要反馈")
        }

        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let iso = ISO8601DateFormatter()
        let spring = Agenda.parse("两点半开会", now: iso.date(from: "2026-03-08T09:41:00Z")!, calendar: pacific)
        check(spring.due == nil && spring.issue != nil, "The upcoming 02:30 is skipped by the spring clock change")
        let fall = Agenda.parse("一点半开会", now: iso.date(from: "2026-11-01T08:45:00Z")!, calendar: pacific)
        check(fall.due == iso.date(from: "2026-11-01T09:30:00Z"), "The second 01:30 is still ahead during the fall clock change")
        func reminder(_ title: String, _ due: Date?, created: Int = 0, done: Bool = false) -> Reminder {
            Reminder(id: UUID(), title: title, due: due, completedAt: done ? now : nil,
                     createdAt: now.addingTimeInterval(Double(created)))
        }
        let earlier = reminder("已经到点", now.addingTimeInterval(-600))
        let first = reminder("15:00 开会", date(2026, 12, 31, 15, 0))
        let next = reminder("17:00 工作", date(2026, 12, 31, 17, 0))
        let unscheduled = reminder("无时间", nil)
        let laterCapture = reminder("随后记录", nil, created: 20)
        let finished = reminder("已处理", now, done: true)
        var inputs = [laterCapture, unscheduled, next, first, earlier, finished]
        check(Agenda.ordered(inputs).map(\.id) == [earlier, first, next, unscheduled, laterCapture].map(\.id),
              "待办顺序应为已到点、最近将到、其他定时、无时间，已完成不再出现")
        for item in [earlier, first, next] {
            let index = inputs.firstIndex(where: { $0.id == item.id })!
            inputs[index].completedAt = now
            check(!Agenda.ordered(inputs).contains(where: { $0.id == item.id }), "完成后应移出待办")
            let expectedNext = item.id == earlier.id ? first : (item.id == first.id ? next : unscheduled)
            check(Agenda.ordered(inputs).first?.id == expectedNext.id, "完成「\(item.title)」后的下一件顺序")
        }
        check(Agenda.ordered([finished]).isEmpty, "全部完成后不显示下一件")
        let meeting = date(2026, 12, 31, 15, 0)
        check(Agenda.focusTime(meeting, now: meeting.addingTimeInterval(-480)) == "还有 8分钟", "会前八分钟")
        check(Agenda.focusTime(meeting, now: meeting) == "现在到点", "整点会议")
        check(Agenda.focusTime(meeting, now: meeting.addingTimeInterval(180)) == "已过 3分钟", "开会三分钟后")
        check(Agenda.focusTime(meeting, now: meeting.addingTimeInterval(-86400)) == "明天", "跨日显示日期")
        for message in failed { print("FAIL " + message) }
        print("Agenda checks: \(passed) passed, \(failed.count) failed")
        if !failed.isEmpty { exit(1) }
    }
}
