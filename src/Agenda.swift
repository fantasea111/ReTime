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
  private static let number = "[0-9０-９零〇一二两三四五六七八九十]+"
  private static let datePattern = try! NSRegularExpression(pattern:
    #"(?:(?:(?<year>[0-9０-９]{4})年)?(?<month>[0-9０-９]{1,2})月(?<day>[0-9０-９]{1,2})[日号]|(?<![0-9０-９./-])(?:(?<isoYear>[0-9０-９]{4})/)?(?<isoMonth>[0-9０-９]{1,2})/(?<isoDay>[0-9０-９]{1,2})(?![0-9０-９/])|(?<![0-9０-９-])(?<longYear>[0-9０-９]{4})-(?<longMonth>[0-9０-９]{1,2})-(?<longDay>[0-9０-９]{1,2})(?![0-9０-９-])|(?<week>(?:本|这|下)?(?:周|星期|礼拜))(?<weekday>[一二三四五六日天])|(?<word>大后天|后天|明天|明早|明晚|今天|今日|今早|今晚))"#)
  private static let periodPattern = try! NSRegularExpression(pattern: "凌晨|早上|上午|中午|下午(?!茶)|傍晚|晚上")
  private static let timePattern = try! NSRegularExpression(pattern:
    #"(?<![a-zA-Z0-9０-９.．])(?:(?:(?<halfHour>半个?小时)|(?<hours>\#(number))个?(?:半小时|小时)(?:(?<andHalf>半)|(?<extra>\#(number))分钟?)?|(?<minutes>\#(number))分钟?)(?:之|以)?后|(?<hour>\#(number))\s*(?:[:：](?<minute>\#(number))?|[点點时時](?:(?<half>半)|(?<quarter>[一三])刻|(?<spoken>[0-9０-９]+|[零〇一二两三四五六七八九十]+(?=分))分?)?(?:钟|整)?))"#)
  private static let vagueDay = try! NSRegularExpression(pattern: "下周末|本周末|这周末|周末|月底|月末|月初|年底|年末|明年|下个月|[上下]周(?![一二三四五六日天])")
  private static let shortRange = try! NSRegularExpression(pattern:
    #"\#(number)\s*[-–—~～至到]\s*(?:凌晨|早上|上午|中午|下午|傍晚|晚上)?\#(number)\s*(?:[:：点點时時]|分钟|小时)"#)
  private static let edge = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,。；;"))
  private static let ambiguous = "有多个可能的时间，请保留一个，或点日历选择"

  private static func integer(_ text: String) -> Int? {
    if let n = Int(text.folding(options: .widthInsensitive, locale: locale)) { return n }
    func digit(_ c: Character) -> Int? {
      if c == "〇" { return 0 }
      if c == "两" { return 2 }
      return Array("零一二三四五六七八九").firstIndex(of: c)
    }
    if text.count == 1, let c = text.first, c != "十" { return digit(c) }
    if text.count == 2, let first = text.first, digit(first) == 0, let last = text.last { return digit(last) }
    let pair = text.components(separatedBy: "十")
    guard pair.count == 2, pair.allSatisfy({ $0.count <= 1 }),
      let tens = pair[0].isEmpty ? 1 : pair[0].first.flatMap(digit),
      let ones = pair[1].isEmpty ? 0 : pair[1].first.flatMap(digit) else { return nil }
    return tens * 10 + ones
  }

  // Normalize only the joins left by removed time fragments; keep intentional spaces elsewhere.
  private static func itemTitle(_ text: NSString, ranges: [NSRange]) -> String {
    func join(_ left: String, _ right: String) -> String {
      let a = left.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
      var b = right.replacingOccurrences(of: #"^\s+"#, with: "", options: .regularExpression)
      if let last = a.last, "，,；;".contains(last), let first = b.first, "，,；;".contains(first) { b.removeFirst() }
      func latinWord(_ c: Character?) -> Bool { c.map { $0.isASCII && ($0.isLetter || $0.isNumber) } ?? false }
      return a + (latinWord(a.last) && latinWord(b.first) ? " " : "") + b
    }
    var title = ""
    var offset = 0
    for span in ranges.sorted(by: { $0.location < $1.location }) {
      let before = text.substring(with: NSRange(location: offset, length: span.location - offset))
      title = join(title, before)
      title = title.replacingOccurrences(of: #"(?:安排在|定于|定在|改到|提醒我|(?<!现)在)\s*$"#,
                                         with: "", options: .regularExpression)
      offset = NSMaxRange(span)
    }
    let suffix = text.substring(from: offset).replacingOccurrences(of: #"^\s*(?:的(?=\S)|提醒我)\s*"#,
                                                                  with: "", options: .regularExpression)
    title = join(title, suffix).trimmingCharacters(in: edge)
    title = title.replacingOccurrences(of: #"^(?:请)?提醒我\s*"#, with: "", options: .regularExpression)
    title = title.trimmingCharacters(in: edge)
    return title == "请" ? "" : title
  }

  static func parse(_ raw: String, now: Date = Date(), calendar: Calendar = .current) -> Capture {
    let original = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let plain = Capture(title: original)
    let text = original as NSString
    let range = NSRange(location: 0, length: text.length)
    func matches(_ pattern: NSRegularExpression, in source: String? = nil) -> [NSTextCheckingResult] {
      pattern.matches(in: source ?? original, range: range)
    }
    func part(_ match: NSTextCheckingResult?, _ name: String) -> String {
      guard let r = match?.range(withName: name), r.location != NSNotFound else { return "" }
      return text.substring(with: r)
    }
    func error(_ reason: String) -> Capture { Capture(title: original, issue: reason) }
    let durations = matches(timePattern).filter { text.substring(with: $0.range).hasSuffix("后") }
    let days = matches(datePattern).filter { day in
      !durations.contains { NSIntersectionRange(day.range, $0.range).length > 0 }
    }
    let periods = matches(periodPattern)
    // Keep UTF-16 offsets stable so the weekday in 周三三点 cannot become part of the hour.
    let masked = NSMutableString(string: original)
    for token in days + periods + durations {
      masked.replaceCharacters(in: token.range, with: String(repeating: "\u{FFFC}", count: token.range.length))
    }
    let clocks = durations + matches(timePattern, in: masked as String).filter { match in
      // Bare counts such as 一点建议 and 三点要求 often occur inside ordinary notes.
      let tail = text.substring(from: NSMaxRange(match.range))
      let token = text.substring(with: match.range)
      guard token.hasSuffix("点") else { return true }
      let counted = ["点","建议","要求","意见","原因","问题","注意事项","总结","说明","想法","心得","体会","东西","钱","代码"]
      if counted.contains(where: tail.hasPrefix) { return false }
      let before = text.substring(to: match.range.location)
      return !(token == "一点" && before.last.map { "写大小慢快多少好买加改差花有做吃喝留拿带存学想用".contains($0) } == true)
    }
    guard let clock = clocks.first else {
      if let day = days.first, day.range.location == 0 && part(day, "word").isEmpty {
        return error("请在日期后补上时间，或点日历选择")
      }
      return plain
    }
    guard clocks.count == 1, days.count <= 1, periods.count <= 1, matches(shortRange).isEmpty else {
      return error(ambiguous)
    }
    guard matches(vagueDay, in: masked as String).isEmpty else { return error("日期不够明确，请点日历选择具体日期") }
    let day = days.first
    let periodText = periods.first.map { text.substring(with: $0.range) } ?? ""
    let word = part(day, "word")
    let ranges = days.map(\.range) + periods.map(\.range) + [clock.range]
    let title = itemTitle(text, ranges: ranges)
    func result(_ due: Date) -> Capture {
      Capture(title: title, due: due, issue: title.isEmpty ? "还差事项名称，例如「开会」" : nil)
    }
    let time = text.substring(with: clock.range)
    if time.hasSuffix("后") {
      guard day == nil && periods.isEmpty else { return error(ambiguous) }
      var minutes = 0
      for (name, multiplier) in [("hours", 60), ("extra", 1), ("minutes", 1)] {
        let token = part(clock, name)
        if token.isEmpty { continue }
        guard let n = integer(token), n <= (Int(Int32.max) - minutes) / multiplier else { return error("时长超出了支持范围，请另选时间") }
        minutes += n * multiplier
      }
      if time.contains("半") { minutes += 30 }
      guard minutes > 0 else { return error("请输入大于零的时长") }
      let due = now.addingTimeInterval(Double(minutes) * 60)
      guard calendar.component(.year, from: due) <= 9999 else { return error("时长超出了支持范围，请另选时间") }
      return result(due)
    }
    if time.hasSuffix(":") || time.hasSuffix("：") { return error("请补全时间，例如 09:30 开会") }
    var hour = integer(part(clock, "hour")) ?? 99
    let minuteText = part(clock, "minute") + part(clock, "spoken")
    var minute = minuteText.isEmpty ? 0 : integer(minuteText) ?? 99
    if !part(clock, "half").isEmpty { minute = 30 }
    if let quarter = integer(part(clock, "quarter")) { minute = quarter * 15 }
    let implied = ["明早": "早上", "今早": "早上", "明晚": "晚上", "今晚": "晚上"][word] ?? ""
    guard implied.isEmpty || periodText.isEmpty else { return error(ambiguous) }
    let period = periodText.isEmpty ? implied : periodText
    guard hour <= 23, minute < 60, period.isEmpty || hour <= 12 else { return error("请检查时间，可写成 14:30 开会") }
    if ["下午", "晚上", "傍晚"].contains(period) && hour < 12 { hour += 12 }
    if period == "中午" && (1...10).contains(hour) { hour += 12 }
    if ["凌晨", "上午", "早上"].contains(period) && hour == 12 { hour = 0 }

    let today = calendar.startOfDay(for: now)
    var base = today
    var bareWeekday = false
    func dateNumber(_ names: String...) -> Int? { names.lazy.compactMap { integer(part(day, $0)) }.first }
    if let month = dateNumber("month","isoMonth","longMonth"), let d = dateNumber("day","isoDay","longDay") {
      let explicit = dateNumber("year","isoYear","longYear")
      let year = explicit ?? calendar.component(.year, from: today)
      let last = explicit == nil ? year + 8 : year
      guard let date = (year...last).compactMap({ y -> Date? in
        guard y >= 1, let candidate = calendar.date(from: DateComponents(year: y, month: month, day: d)),
          calendar.component(.month, from: candidate) == month, calendar.component(.day, from: candidate) == d,
          explicit != nil || candidate >= today else { return nil }
        return candidate
      }).first else { return error("请检查月、日，或点日历选日期") }
      base = date
    } else if let w = part(day, "weekday").first {
      let weekday = Array("一二三四五六日").firstIndex(of: w) ?? 6
      let week = part(day, "week")
      bareWeekday = ["周","星期","礼拜"].contains(week)
      var offset = weekday - (calendar.component(.weekday, from: today) + 5) % 7
      if week.hasPrefix("下") || (bareWeekday && offset < 0) { offset += 7 }
      base = calendar.date(byAdding: .day, value: offset, to: today) ?? today
    } else if !word.isEmpty {
      let offset = word == "大后天" ? 3 : word == "后天" ? 2 : word.hasPrefix("明") ? 1 : 0
      base = calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }
    // Decide rollover before constructing the final local time, including DST transition days.
    let currentMinute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
    if base == today, hour * 60 + minute < currentMinute, day == nil || bareWeekday {
      base = calendar.date(byAdding: .day, value: bareWeekday ? 7 : 1, to: base) ?? base
    }
    guard let due = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base),
      calendar.isDate(due, inSameDayAs: base), calendar.component(.hour, from: due) == hour,
      calendar.component(.minute, from: due) == minute else {
      return error("当地在夏令时切换时没有这个时刻，请另选时间")
    }
    return result(due)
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
