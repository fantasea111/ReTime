import Foundation

struct Capture {
  var title: String
  var due: Date?
  var issue: String?
}

enum Agenda {
  static let locale = Locale(identifier: "zh_CN")
  static func clock(_ date: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }
  static func day(_ date: Date, now: Date) -> String {
    let cal = Calendar.current
    let days = cal.dateComponents(
      [.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)
    ).day
    switch days {
    case -1: return "昨天"
    case 0: return "今天"
    case 1: return "明天"
    case 2: return "后天"
    default:
      let fmt = DateFormatter()
      fmt.locale = locale
      fmt.dateFormat =
        cal.component(.year, from: date) == cal.component(.year, from: now) ? "M月d日" : "yyyy年M月d日"
      return fmt.string(from: date)
    }
  }
  static func focusTime(_ due: Date, now: Date) -> String {
    guard Calendar.current.isDate(due, inSameDayAs: now) else { return day(due, now: now) }
    let delta = due.timeIntervalSince(now)
    if delta <= 0 && delta > -60 { return "现在到点" }
    let minutes = Int(delta > 0 ? ceil(delta / 60) : floor(-delta / 60))
    let hours = minutes / 60
    let rest = minutes % 60
    let distance = hours > 0 ? "\(hours)小时" + (rest > 0 ? "\(rest)分" : "") : "\(minutes)分钟"
    return (delta > 0 ? "还有 " : "已过 ") + distance
  }
  static func stamp(_ date: Date, now: Date) -> String { day(date, now: now) + " " + clock(date) }
  private static let calendarPrefix = try! NSRegularExpression(
    pattern:
      #"^(?:(?:([0-9０-９]{4})年)?([0-9０-９]{1,2})月([0-9０-９]{1,2})[日号]|(本周|这周|下周|周|星期|礼拜)([一二三四五六日天]))\s*"#
  )
  static func parse(_ raw: String, now: Date = Date(), calendar: Calendar = .current) -> Capture {
    let original = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let plain = Capture(title: original)
    var title = original
    var explicitDay: Date?
    var bareWeekday = false
    let range = NSRange(original.startIndex..., in: original)
    if let match = calendarPrefix.firstMatch(in: original, range: range),
      let prefix = Range(match.range, in: original)
    {
      func token(_ index: Int) -> String {
        guard let range = Range(match.range(at: index), in: original) else { return "" }
        return String(original[range]).folding(options: .widthInsensitive, locale: locale)
      }
      if let month = Int(token(2)), let day = Int(token(3)) {
        let currentYear = calendar.component(.year, from: now)
        let year = Int(token(1)) ?? currentYear
        let lastYear = token(1).isEmpty ? year + 8 : year
        for candidate in year...lastYear {
          let parts = DateComponents(year: candidate, month: month, day: day)
          guard let date = calendar.date(from: parts),
            calendar.component(.month, from: date) == month,
            calendar.component(.day, from: date) == day
          else { continue }
          if token(1).isEmpty && date < calendar.startOfDay(for: now) { continue }
          explicitDay = date
          break
        }
        if explicitDay == nil { return Capture(title: original, issue: "请检查月、日，或点日历选日期") }
      } else {
        let index = ["一": 0, "二": 1, "三": 2, "四": 3, "五": 4, "六": 5, "日": 6, "天": 6][token(5)] ?? 0
        let today = (calendar.component(.weekday, from: now) + 5) % 7
        let week = token(4)
        bareWeekday = ["周", "星期", "礼拜"].contains(week)
        var offset = index - today
        if week == "下周" || (bareWeekday && offset < 0) { offset += 7 }
        explicitDay = calendar.date(byAdding: .day, value: offset, to: now)
      }
      title = String(original[prefix.upperBound...]).trimmingCharacters(in: .whitespaces)
    }
    let pattern =
      #"^(?:(今天|今日|明天|明早|明晚|后天)\s*)?(?:(凌晨|早上|上午|中午|下午|傍晚|晚上)\s*)?([0-9０-９零〇一二两三四五六七八九十]+)\s*(?:[:：]([0-9０-９零〇一二两三四五六七八九十]+)|[点點时時](?:(半)|([0-9０-９]+|[零〇一二两三四五六七八九十]+(?=分))分?)?)\s*[，,]?\s*(.*)$"#
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title))
    else {
      if title.range(
        of: #"^(?:(?:今天|今日|明天|明早|明晚|后天|凌晨|早上|上午|中午|下午|傍晚|晚上)\s*)*[0-9０-９一二三四五六七八九十两]+\s*[:：]"#,
        options: .regularExpression) != nil
      {
        return Capture(title: title, issue: "请补全时间，例如 09:30 开会")
      }
      if explicitDay != nil {
        return Capture(title: original, issue: "请在日期后补上时间，或点日历选择")
      }
      return plain
    }
    func part(_ i: Int) -> String {
      guard let r = Range(match.range(at: i), in: title) else { return "" }
      return String(title[r])
    }
    func integer(_ s: String) -> Int? {
      if let n = Int(s.folding(options: .widthInsensitive, locale: locale)) { return n }
      let digits: [Character: Int] = [
        "零": 0, "〇": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8,
        "九": 9,
      ]
      if s.count == 1, let c = s.first, let d = digits[c] { return d }
      let pair = s.components(separatedBy: "十")
      guard pair.count == 2, pair.allSatisfy({ $0.count <= 1 }) else { return nil }
      guard let tens = pair[0].isEmpty ? 1 : pair[0].first.flatMap({ digits[$0] }),
        let ones = pair[1].isEmpty ? 0 : pair[1].first.flatMap({ digits[$0] })
      else { return nil }
      return tens * 10 + ones
    }
    let dateWord = part(1)
    let period = part(2)
    var hour = integer(part(3)) ?? 99
    let minuteText = part(4) + part(6)
    let minute = part(5).isEmpty ? (minuteText.isEmpty ? 0 : integer(minuteText) ?? 99) : 30
    let explicitPeriod = !period.isEmpty || dateWord == "明早" || dateWord == "明晚"
    guard hour <= 23, minute < 60, !explicitPeriod || hour <= 12 else {
      return Capture(title: title, issue: "请检查时间，可写成 14:30 开会")
    }
    if (["下午", "晚上", "傍晚"].contains(period) || dateWord == "明晚") && hour < 12 { hour += 12 }
    if period == "中午" && (1...10).contains(hour) { hour += 12 }
    if (["凌晨", "上午", "早上"].contains(period) || dateWord == "明早") && hour == 12 { hour = 0 }
    let offset = dateWord == "后天" ? 2 : (dateWord.hasPrefix("明") ? 1 : 0)
    guard let base = calendar.date(byAdding: .day, value: offset, to: explicitDay ?? now),
      var due = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base)
    else { return plain }
    if dateWord.isEmpty && due.addingTimeInterval(60) <= now {
      if bareWeekday {
        due = calendar.date(byAdding: .day, value: 7, to: due) ?? due
      } else if explicitDay == nil {
        due = calendar.date(byAdding: .day, value: 1, to: due) ?? due
      }
    }
    let item = part(7).trimmingCharacters(in: .whitespacesAndNewlines)
    return Capture(title: item, due: due, issue: item.isEmpty ? "还差事项名称，例如「开会」" : nil)
  }

  static func ordered(_ items: [Reminder]) -> [Reminder] {
    items.filter { $0.completedAt == nil }.sorted { lhs, rhs in
      switch (lhs.due, rhs.due) {
      case let (a?, b?) where a != b: return a < b
      case (_?, nil): return true
      case (nil, _?): return false
      default:
        return lhs.createdAt == rhs.createdAt
          ? lhs.id.uuidString < rhs.id.uuidString : lhs.createdAt < rhs.createdAt
      }
    }
  }
}
