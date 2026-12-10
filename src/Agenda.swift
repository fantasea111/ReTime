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
  static func day(_ date: Date, now: Date, language: AppLanguage = .chinese) -> String {
    let cal = Calendar.current
    let days = cal.dateComponents(
      [.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)
    ).day
    switch days {
    case -1: return language.text("昨天", "Yesterday")
    case 0: return language.text("今天", "Today")
    case 1: return language.text("明天", "Tomorrow")
    case 2: return language.text("后天", "In 2 days")
    default:
      let fmt = DateFormatter()
      fmt.locale = language.locale
      let sameYear = cal.component(.year, from: date) == cal.component(.year, from: now)
      if language == .chinese {
        fmt.dateFormat = sameYear ? "M月d日" : "yyyy年M月d日"
      } else {
        fmt.setLocalizedDateFormatFromTemplate(sameYear ? "MMMd" : "yMMMd")
      }
      return fmt.string(from: date)
    }
  }
  static func focusTime(_ due: Date, now: Date, language: AppLanguage = .chinese) -> String {
    guard Calendar.current.isDate(due, inSameDayAs: now) else { return day(due, now: now, language: language) }
    let delta = due.timeIntervalSince(now)
    if delta <= 0 && delta > -60 { return language.text("现在到点", "Due now") }
    let minutes = Int(delta > 0 ? ceil(delta / 60) : floor(-delta / 60))
    let hours = minutes / 60
    let rest = minutes % 60
    if language == .english {
      let distance = hours > 0 ? "\(hours)h" + (rest > 0 ? " \(rest)m" : "") : "\(minutes)m"
      return delta > 0 ? "In \(distance)" : "\(distance) ago"
    }
    let distance = hours > 0 ? "\(hours)小时" + (rest > 0 ? "\(rest)分" : "") : "\(minutes)分钟"
    return (delta > 0 ? "还有 " : "已过 ") + distance
  }
  static func stamp(_ date: Date, now: Date, language: AppLanguage = .chinese) -> String {
    day(date, now: now, language: language) + " " + clock(date)
  }
  private static let number = "[0-9０-９零〇一二两三四五六七八九十]+"
  private static let dayUnit = #"天|周|个?(?:星期|礼拜)"#
  private static let relativeDay = #"(?<![0-9０-９零〇一二两三四五六七八九十.．])(?:再过|(?=\#(number)\s*(?:\#(dayUnit))(?:之|以)?后))(?<zhDays>\#(number))\s*(?<zhDayUnit>\#(dayUnit))(?:(?:之|以)?后)?"#
  // Reject a whole unsupported count before masking dates; never use a numeric tail on its own.
  private static let invalidCount = #"(?:[.．][0-9０-９]+|[-−－负]\s*\#(number)|[百千万億亿][零〇一二两三四五六七八九十百千万億亿]*)"#
  private static let invalidDayOffset = try! NSRegularExpression(pattern:
    #"\#(invalidCount)\s*(?:\#(dayUnit))(?:之|以)?后|再过[0-9０-９]*\#(invalidCount)\s*(?:\#(dayUnit))"# + "|" +
    #"(?i:\b(?:in|after)\s+[0-9]*\#(invalidCount)\s+(?:days?|weeks?)\b|\#(invalidCount)\s+(?:days?|weeks?)\s+from\s+now\b)"#)
  private static let datePattern = try! NSRegularExpression(pattern: EnglishTime.date + "|" +
    #"(?:(?:(?<year>[0-9０-９]{4})年)?(?<month>[0-9０-９]{1,2})月(?<day>[0-9０-９]{1,2})[日号]|(?<![0-9０-９./-])(?:(?<isoYear>[0-9０-９]{4})/)?(?<isoMonth>[0-9０-９]{1,2})/(?<isoDay>[0-9０-９]{1,2})(?![0-9０-９/])|(?<![0-9０-９-])(?<longYear>[0-9０-９]{4})-(?<longMonth>[0-9０-９]{1,2})-(?<longDay>[0-9０-９]{1,2})(?![0-9０-９-])|\#(relativeDay)|(?<week>(?:下下|本|这|下)?(?:周|星期|礼拜))(?<weekday>[一二三四五六日天])|(?<word>大后天|后天|明天|明早|明晚|今天|今日|今早|今晚))"#)
  private static let periodPattern = try! NSRegularExpression(pattern: EnglishTime.period + "|凌晨|早上|上午|中午|下午(?!茶)|傍晚|晚上")
  private static let timePattern = try! NSRegularExpression(pattern: EnglishTime.clock + "|" +
    #"(?<![a-zA-Z0-9０-９.．])(?:(?<zhDuration>(?<zhIntro>再过)?(?:(?<halfHour>半个?小时)|(?<zhQuarters>[一二两三123１２３])刻钟|(?<hours>\#(number))个?(?:半小时|小时)(?:(?<andHalf>半)|(?<extra>\#(number))分钟?)?|(?<minutes>\#(number))分钟?)(?<zhAfter>(?:之|以)?后)?)|(?<hour>\#(number))\s*(?:[:：](?<minute>\#(number))?|[点點时時](?:(?<half>半)|(?<quarter>[一三])刻|(?<spoken>[0-9０-９]+|[零〇一二两三四五六七八九十]+(?=分))分?)?(?:钟|整(?![理合改顿修治备队装]))?))"#)
  private static let vagueDay = try! NSRegularExpression(pattern: EnglishTime.vagueDate + "|下周末|本周末|这周末|周末|月底|月末|月初|年底|年末|明年|下个月|[上下]周(?![一二三四五六日天])")
  private static let shortRange = try! NSRegularExpression(pattern: EnglishTime.shortRange + "|" +
    #"\#(number)\s*[-–—~～至到]\s*(?:凌晨|早上|上午|中午|下午|傍晚|晚上)?\#(number)\s*(?:[:：点點时時]|分钟|小时)"#)
  private static let edge = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,。；;"))
  private static let ambiguous = "有多个可能的时间，请保留一个，或点日历选择"
  private static let skippedTime = "当地在夏令时切换时没有这个时刻，请另选时间"

  // Try the morning and evening readings in local calendar order, including a repeated DST hour.
  private static func nextSpokenClock(hour: Int, minute: Int, now: Date, calendar: Calendar) -> Date? {
    let current = calendar.dateInterval(of: .minute, for: now)?.start ?? now
    let currentMinute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
    let today = calendar.startOfDay(for: now)
    for offset in 0...1 {
      guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
      for h in [hour % 12, hour % 12 + 12] {
        var exists = false
        for occurrence in [Calendar.RepeatedTimePolicy.first, .last] {
          if let date = calendar.date(bySettingHour: h, minute: minute, second: 0, of: day,
                                      matchingPolicy: .strict, repeatedTimePolicy: occurrence),
             calendar.isDate(date, inSameDayAs: day) {
            exists = true
            if date >= current { return date }
          }
        }
        if !exists && (offset > 0 || h * 60 + minute >= currentMinute) { return nil }
      }
    }
    return nil
  }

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
      title = title.replacingOccurrences(of: #"(?:安排在|定于|定在|改到|提醒我|(?<!现)在|(?i:\b(?:at|on)))\s*$"#,
                                         with: "", options: .regularExpression)
      offset = NSMaxRange(span)
    }
    let suffix = text.substring(from: offset).replacingOccurrences(of: #"^\s*(?:的(?=\S)|提醒我)\s*"#,
                                                                  with: "", options: .regularExpression)
    title = join(title, suffix).trimmingCharacters(in: edge)
    title = title.replacingOccurrences(of: #"^(?:请)?提醒我\s*"#, with: "", options: .regularExpression)
    title = title.trimmingCharacters(in: edge)
    title = title.replacingOccurrences(of: #"(?i)^(?:please\s+)?remind\s+me\b(?:\s+to\b)?[\s,]*"#,
                                      with: "", options: .regularExpression)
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
    let durations = matches(timePattern).filter { token in
      ["zhIntro", "zhAfter", "enIntro", "enAfter"].contains { !part(token, $0).isEmpty }
    }
    let days = matches(datePattern).filter { day in
      !durations.contains { NSIntersectionRange(day.range, $0.range).length > 0 }
    }
    let periods = matches(periodPattern).filter { period in
      guard !part(period, "trailingPeriod").isEmpty else { return true }
      // A bare trailing period belongs to its date in “at 3 tomorrow afternoon”.
      return days.contains { day in
        let end = NSMaxRange(day.range)
        guard end <= period.range.location else { return false }
        let gap = text.substring(with: NSRange(location: end, length: period.range.location - end))
        return gap.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      }
    }
    // Keep UTF-16 offsets stable so the weekday in 周三三点 cannot become part of the hour.
    let masked = NSMutableString(string: original)
    for token in days + periods + durations {
      masked.replaceCharacters(in: token.range, with: String(repeating: "\u{FFFC}", count: token.range.length))
    }
    let clocks = durations + matches(timePattern, in: masked as String).filter { match in
      if !part(match, "zhDuration").isEmpty || !part(match, "enRelative").isEmpty { return false }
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
      if let day = days.first, day.range.location == 0 && part(day, "word").isEmpty
        && part(day, "enDay").isEmpty && part(day, "enWeekday").isEmpty
        && part(day, "zhDays").isEmpty && part(day, "daysAhead").isEmpty && part(day, "fromDays").isEmpty
        && part(day, "enDayOfMonth").isEmpty && part(day, "dayFirst").isEmpty {
        return error("请在日期后补上时间，或点日历选择")
      }
      return plain
    }
    guard clocks.count == 1, days.count <= 1, periods.count <= 1, matches(shortRange).isEmpty else {
      return error(ambiguous)
    }
    guard matches(invalidDayOffset).isEmpty, matches(vagueDay, in: masked as String).isEmpty else {
      return error("日期不够明确，请点日历选择具体日期")
    }
    let day = days.first
    let partOfDay = part(periods.first, "qualifiedPeriod") + part(periods.first, "adjacentPeriod") + part(periods.first, "trailingPeriod")
    let thisPeriod = !part(periods.first, "thisPeriod").isEmpty
    if thisPeriod && day != nil { return error(ambiguous) }
    let periodText = ["morning":"上午", "afternoon":"下午", "evening":"晚上"][partOfDay.lowercased()]
      ?? periods.first.map { text.substring(with: $0.range) } ?? ""
    let word = part(day, "word")
    let ranges = days.map(\.range) + periods.map(\.range) + [clock.range]
    let title = itemTitle(text, ranges: ranges)
    func result(_ due: Date) -> Capture {
      Capture(title: title, due: due, issue: title.isEmpty ? "还差事项名称，例如「开会」" : nil)
    }
    let time = text.substring(with: clock.range)
    let enRelative = !part(clock, "enRelative").isEmpty
    if !part(clock, "zhDuration").isEmpty || enRelative {
      guard day == nil && periods.isEmpty else { return error(ambiguous) }
      var minutes = 0
      if time.contains("半") || !part(clock, "enHalf").isEmpty || !part(clock, "enMixedHalf").isEmpty { minutes = 30 }
      if !part(clock, "enQuarter").isEmpty { minutes = 15 }
      let units = [("hours", 60), ("extra", 1), ("minutes", 1), ("zhQuarters", 15),
                   ("enHours", 60), ("enExtra", 1), ("enMinutes", 1)]
      for (name, multiplier) in units {
        let token = part(clock, name)
        if token.isEmpty { continue }
        guard let n = enRelative ? EnglishTime.quantity(token) : integer(token), n <= (Int(Int32.max) - minutes) / multiplier else { return error("时长超出了支持范围，请另选时间") }
        minutes += n * multiplier
      }
      guard minutes > 0 else { return error("请输入大于零的时长") }
      let due = now.addingTimeInterval(Double(minutes) * 60)
      guard calendar.component(.year, from: due) <= 9999 else { return error("时长超出了支持范围，请另选时间") }
      return result(due)
    }
    if time.hasSuffix(":") || time.hasSuffix("：") { return error("请补全时间，例如 09:30 开会") }
    let fixed = part(clock, "fixed").lowercased()
    let meridiem = part(clock, "meridiem").lowercased().first
    let rawHour = part(clock, "hour") + part(clock, "enHour") + part(clock, "atHour")
    var hour = fixed == "noon" ? 12 : fixed == "midnight" ? 0 : integer(rawHour) ?? 99
    let minuteText = part(clock, "minute") + part(clock, "spoken") + part(clock, "enMinute") + part(clock, "atMinute")
    var minute = minuteText.isEmpty ? 0 : integer(minuteText) ?? 99
    if !part(clock, "half").isEmpty { minute = 30 }
    if let quarter = integer(part(clock, "quarter")) { minute = quarter * 15 }
    let englishDay = part(day, "enDay").lowercased()
    let implied = englishDay == "tonight" ? "晚上" : ["明早": "早上", "今早": "早上", "明晚": "晚上", "今晚": "晚上"][word] ?? ""
    guard implied.isEmpty || periodText.isEmpty else { return error(ambiguous) }
    let period = periodText.isEmpty ? implied : periodText
    let invalidTime = "请检查时间，可写成 14:30 开会"
    guard hour <= 23, minute < 60, period.isEmpty || hour <= 12 else { return error(invalidTime) }
    let bareAt = !part(clock, "atHour").isEmpty && !time.contains(":")
    let spokenAt = bareAt && text.substring(from: NSMaxRange(clock.range))
      .range(of: EnglishTime.endOfClockClause, options: .regularExpression) != nil
    let paddedHour = rawHour.count > 1 && rawHour.first.map { "0０零〇".contains($0) } == true
    if day == nil && period.isEmpty && (1...12).contains(hour) && !paddedHour
      && (time.contains("点") || time.contains("點") || spokenAt) {
      guard let date = nextSpokenClock(hour: hour, minute: minute, now: now, calendar: calendar) else {
        return error(skippedTime)
      }
      return result(date)
    }
    if bareAt && period.isEmpty && (1...12).contains(hour) {
      return error("请补全时间，例如 09:30 开会")
    }
    // Midnight specified as part of an evening closes the named day.
    let eveningMidnight = period == "晚上" && (hour == 12 || fixed == "midnight")
    if eveningMidnight {
      guard fixed != "noon", meridiem != "p" else { return error(ambiguous) }
      hour = 0
    } else if let meridiem {
      guard (1...12).contains(hour) else { return error(invalidTime) }
      if !period.isEmpty && (["下午","傍晚","晚上"].contains(period) ? meridiem != "p" :
        period == "中午" ? false : meridiem != "a") { return error(ambiguous) }
      hour = hour % 12 + (meridiem == "p" ? 12 : 0)
    } else if fixed.isEmpty {
      if ["下午", "晚上", "傍晚"].contains(period) && hour < 12 { hour += 12 }
      if period == "中午" && (1...10).contains(hour) { hour += 12 }
      if ["凌晨", "上午", "早上"].contains(period) && hour == 12 { hour = 0 }
    }
    let today = calendar.startOfDay(for: now)
    var base = today
    var bareWeekday = false
    func dateNumber(_ names: String...) -> Int? { names.lazy.compactMap { integer(part(day, $0)) }.first }
    let monthName = part(day, "enMonth") + part(day, "monthLast")
    if let month = EnglishTime.monthNumber(monthName) ?? dateNumber("month","isoMonth","longMonth"),
      let d = dateNumber("day","isoDay","longDay","enDayOfMonth","dayFirst") {
      let explicit = dateNumber("year","isoYear","longYear","enYear")
      let year = explicit ?? calendar.component(.year, from: today)
      let last = explicit == nil ? year + 8 : year
      guard let date = (year...last).compactMap({ y -> Date? in
        guard y >= 1, let candidate = calendar.date(from: DateComponents(year: y, month: month, day: d)),
          calendar.component(.month, from: candidate) == month, calendar.component(.day, from: candidate) == d,
          explicit != nil || candidate >= today else { return nil }
        return candidate
      }).first else { return error("请检查月、日，或点日历选日期") }
      base = date
    } else if !part(day, "weekday").isEmpty || !part(day, "enWeekday").isEmpty {
      let weekday = EnglishTime.weekdayIndex(part(day, "enWeekday"))
        ?? part(day, "weekday").first.flatMap { Array("一二三四五六日").firstIndex(of: $0) } ?? 6
      let week = part(day, "week") + part(day, "enWeek").lowercased()
      bareWeekday = ["","周","星期","礼拜"].contains(week)
      var offset = weekday - (calendar.component(.weekday, from: today) + 5) % 7
      if week.hasPrefix("下") || week == "next" || (bareWeekday && offset < 0) { offset += 7 }
      if week.hasPrefix("下下") { offset += 7 }
      if week == "last" { offset -= 7 }
      base = calendar.date(byAdding: .day, value: offset, to: today) ?? today
    } else if !part(day, "zhDays").isEmpty || !part(day, "daysAhead").isEmpty || !part(day, "fromDays").isEmpty {
      let count = integer(part(day, "zhDays")) ?? EnglishTime.quantity(part(day, "daysAhead") + part(day, "fromDays"))
      let unit = part(day, "zhDayUnit") + part(day, "daysUnit") + part(day, "fromDayUnit")
      let multiplier = unit == "天" || unit.lowercased().hasPrefix("day") ? 1 : 7
      guard let offset = count, offset <= 3_652_058 / multiplier,
        let candidate = calendar.date(byAdding: .day, value: offset * multiplier, to: today),
        calendar.component(.year, from: candidate) <= 9999 else { return error("日期超出了支持范围，请另选日期") }
      base = candidate
    } else if !word.isEmpty || !englishDay.isEmpty {
      let offset: Int
      switch englishDay {
      case "yesterday": offset = -1
      case "tomorrow": offset = 1
      case let day where day.contains("after"): offset = 2
      default: offset = word == "大后天" ? 3 : word == "后天" ? 2 : word.hasPrefix("明") ? 1 : 0
      }
      base = calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }
    if eveningMidnight {
      guard let next = calendar.date(byAdding: .day, value: 1, to: base),
        calendar.component(.year, from: next) <= 9999 else { return error("日期超出了支持范围，请另选日期") }
      base = next
    }
    // Decide rollover before constructing the final local time, including DST transition days.
    let currentMinute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
    if base == today, hour * 60 + minute < currentMinute, (day == nil && !thisPeriod) || bareWeekday {
      base = calendar.date(byAdding: .day, value: bareWeekday ? 7 : 1, to: base) ?? base
    }
    guard let due = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base),
      calendar.isDate(due, inSameDayAs: base), calendar.component(.hour, from: due) == hour,
      calendar.component(.minute, from: due) == minute else {
      return error(skippedTime)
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
