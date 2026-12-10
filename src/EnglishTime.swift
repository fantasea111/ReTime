import Foundation

// English tokens feed the same calendar and ambiguity rules as Chinese input.
enum EnglishTime {
  private static let start =
    #"(?<![A-Za-z0-9_.．])"#
  private static let end =
    #"(?![A-Za-z0-9_’'])"#
  private static let weekday =
    #"mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs(?:day)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?"#
  private static let month =
    #"jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?"#
  private static let count =
    #"(?:[0-9]+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty)"#
  private static let dayWord =
    #"(?<enDay>(?:the\s+)?day\s+after\s+tomorrow|tomorrow|today|tonight|yesterday)"#
  private static let dayOffset =
    #"(?:in\s+(?<daysAhead>\#(count))\s+(?<daysUnit>days?|weeks?)|(?<fromDays>\#(count))\s+(?<fromDayUnit>days?|weeks?)\s+from\s+now)"#
  private static let weekDayName =
    #"(?:(?<enWeek>next|this|last)\s+)?(?<enWeekday>\#(weekday))\.?"#
  private static let monthDate =
    #"(?:(?<enMonth>\#(month))\.?\s+(?<enDayOfMonth>[0-9]{1,2})(?:st|nd|rd|th)?|(?<dayFirst>[0-9]{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(?<monthLast>\#(month))\.?)(?:,?\s+(?<enYear>[0-9]{4}))?"#
  static let date =
    #"(?i:\#(start)(?:on\s+)?(?:\#(dayWord)|\#(dayOffset)|\#(weekDayName)|\#(monthDate))\#(end))"#
  private static let hours =
    #"(?:hours?|hrs?|h)"#
  private static let minutes =
    #"(?:minutes?|mins?|m)"#
  private static let hourDuration =
    #"(?<enHours>\#(count))\s*\#(hours)(?:(?:\s+(?:and\s+)?|(?=[0-9]))(?<enExtra>\#(count))\s*\#(minutes)|\s+and\s+(?<enMixedHalf>a\s+half))?"#
  private static let duration =
    #"(?<enRelative>(?<enIntro>in\s+)?(?:(?<enHalf>half\s+(?:an?\s+)?hour)|(?<enQuarter>(?:a|one)\s+quarter\s+(?:of\s+an?\s+)?hour)|\#(hourDuration)|(?<enMinutes>\#(count))\s*\#(minutes))(?<enAfter>\s+from\s+now)?)"#
  private static let amOrPm =
    #"[ap]\.?m\.?"#
  private static let twelveHour =
    #"(?<enHour>[0-9]+)(?::(?<enMinute>[0-9]+))?\s*(?<meridiem>\#(amOrPm))"#
  static let clock =
    #"(?i:\#(start)(?:\#(duration)|(?:at\s+)?(?:\#(twelveHour)|(?<fixed>noon|midnight))|at\s+(?<atHour>[0-9]+)(?::(?<atMinute>[0-9]*))?)\#(end))"#
  static let period =
    #"(?i:\#(start)(?:(?:in\s+the|(?<thisPeriod>this))\s+(?<qualifiedPeriod>morning|afternoon|evening)|(?<adjacentPeriod>morning|afternoon|evening)(?=\s+(?:at\s+)?[0-9])|(?<trailingPeriod>morning|afternoon|evening))\#(end))"#
  private static let rangeJoin =
    #"\s*(?:[-–—~]|to|or)\s*"#
  // Bare “at 5” must end a clause. “Look at 5 sketches” and “at 5 to 6” need clarification.
  static let endOfClockClause = #"^\s*(?:$|[,，;；]|[.!?。！？]\s*$)"#
  static let shortRange =
    #"(?i:\#(start)(?:(?:between\s+[0-9]{1,2}\s+and\s+|[0-9]{1,2}\#(rangeJoin))[0-9]{1,2}(?=\s*(?:\#(amOrPm)|:[0-9]))|(?:[0-9]{1,2}(?::[0-9]{2})?\s*\#(amOrPm)|[0-9]{1,2}:[0-9]{2})\#(rangeJoin)[0-9]{1,2}(?![0-9])))"#
  static let vagueDate =
    #"(?i:\#(start)(?:(?:this|next|last)\s+(?:weekend|week|month|year)|(?:this\s+)?weekend|(?:in|after)\s+\#(count)\s+(?:days?|weeks?|months?))\#(end))"#

  private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
  private static let weekdays = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
  private static let quantities = ["one": 1, "a": 1, "an": 1, "two": 2, "three": 3, "four": 4, "five": 5,
                                  "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11,
                                  "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30]

  static func monthNumber(_ name: String) -> Int? {
    months.firstIndex(of: String(name.lowercased().prefix(3))).map { $0 + 1 }
  }

  static func weekdayIndex(_ name: String) -> Int? {
    weekdays.firstIndex(of: String(name.lowercased().prefix(3)))
  }

  static func quantity(_ token: String) -> Int? { quantities[token.lowercased()] ?? Int(token) }
}
