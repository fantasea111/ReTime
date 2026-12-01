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
        func expect(_ text: String, _ title: String, _ due: Date?) {
            let capture = parse(text)
            check(capture.title == title && capture.due == due && capture.issue == nil,
                  "输入「\(text)」的预期标题或时间有差异（实际标题「\(capture.title)」）")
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
        expect("确认 15:00 的会议", "确认 15:00 的会议", nil)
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
