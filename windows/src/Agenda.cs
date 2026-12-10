using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text.RegularExpressions;

namespace ReTime
{
    internal sealed class CaptureResult
    {
        public string Title { get; private set; }
        public DateTime? Due { get; private set; }
        public string Error { get; private set; }

        public CaptureResult(string title, DateTime? due = null, string error = null)
        {
            Title = title;
            Due = due;
            Error = error;
        }
    }

    internal static class Agenda
    {
        private const string Number = "[0-9０-９零〇一二两三四五六七八九十]+";
        private const string DayUnit = @"天|周|个?(?:星期|礼拜)";
        private const string RelativeDay = @"(?<![0-9０-９零〇一二两三四五六七八九十.．])(?:再过|(?=" + Number + @"\s*(?:" + DayUnit +
            @")(?:之|以)?后))(?<zhDays>" + Number + @")\s*(?<zhDayUnit>" + DayUnit + @")(?:(?:之|以)?后)?";
        // Reject a whole unsupported count before masking dates; never use a numeric tail on its own.
        private const string InvalidCount = @"(?:[.．][0-9０-９]+|[-−－负]\s*" + Number +
            @"|[百千万億亿][零〇一二两三四五六七八九十百千万億亿]*)";
        private static readonly Regex InvalidDayOffset = new Regex(
            InvalidCount + @"\s*(?:" + DayUnit + @")(?:之|以)?后|再过[0-9０-９]*" + InvalidCount + @"\s*(?:" + DayUnit + @")|" +
            @"(?i:\b(?:in|after)\s+[0-9]*" + InvalidCount + @"\s+(?:days?|weeks?)\b|" + InvalidCount +
            @"\s+(?:days?|weeks?)\s+from\s+now\b)", RegexOptions.CultureInvariant);
        private static readonly Regex DatePattern = new Regex(EnglishTime.Date + "|" +
            @"(?:(?:(?<year>[0-9０-９]{4})年)?(?<month>[0-9０-９]{1,2})月(?<day>[0-9０-９]{1,2})[日号]|(?<![0-9０-９./-])(?:(?<isoYear>[0-9０-９]{4})/)?(?<isoMonth>[0-9０-９]{1,2})/(?<isoDay>[0-9０-９]{1,2})(?![0-9０-９/])|(?<![0-9０-９-])(?<longYear>[0-9０-９]{4})-(?<longMonth>[0-9０-９]{1,2})-(?<longDay>[0-9０-９]{1,2})(?![0-9０-９-])|" + RelativeDay + @"|(?<week>(?:下下|本|这|下)?(?:周|星期|礼拜))(?<weekday>[一二三四五六日天])|(?<word>大后天|后天|明天|明早|明晚|今天|今日|今早|今晚))", RegexOptions.CultureInvariant);
        private static readonly Regex PeriodPattern = new Regex(EnglishTime.Period + "|" + "凌晨|早上|上午|中午|下午(?!茶)|傍晚|晚上", RegexOptions.CultureInvariant);
        private static readonly Regex TimePattern = new Regex(EnglishTime.Clock + "|" +
            @"(?<![a-zA-Z0-9０-９.．])(?:(?<zhDuration>(?<zhIntro>再过)?(?:(?<halfHour>半个?小时)|(?<zhQuarters>[一二两三123１２３])刻钟|(?<hours>" + Number +
            @")个?(?:半小时|小时)(?:(?<andHalf>半)|(?<extra>" + Number + @")分钟?)?|(?<minutes>" + Number +
            @")分钟?)(?<zhAfter>(?:之|以)?后)?)|(?<hour>" + Number + @")\s*(?:[:：](?<minute>" + Number +
            @")?|[点點时時](?:(?<half>半)|(?<quarter>[一三])刻|(?<spoken>[0-9０-９]+|[零〇一二两三四五六七八九十]+(?=分))分?)?(?:钟|整(?![理合改顿修治备队装]))?))", RegexOptions.CultureInvariant);
        private static readonly Regex VagueDay = new Regex(EnglishTime.VagueDate + "|下周末|本周末|这周末|周末|月底|月末|月初|年底|年末|明年|下个月|[上下]周(?![一二三四五六日天])", RegexOptions.CultureInvariant);
        private static readonly Regex ShortRange = new Regex(EnglishTime.ShortRange + "|" + Number + @"\s*[-–—~～至到]\s*(?:凌晨|早上|上午|中午|下午|傍晚|晚上)?" +
            Number + @"\s*(?:[:：点點时時]|分钟|小时)", RegexOptions.CultureInvariant);
        private static readonly string[] CountedWords = { "点", "建议", "要求", "意见", "原因", "问题", "注意事项", "总结", "说明", "想法", "心得", "体会", "东西", "钱", "代码" };
        private const string Ambiguous = "有多个可能的时间，请保留一个，或点日历选择";
        private const string SkippedTime = "当地在夏令时切换时没有这个时刻，请另选时间";

        private static DateTime? NextSpokenClock(int hour, int minute, DateTime now)
        {
            DateTime current = now.AddTicks(-(now.Ticks % TimeSpan.TicksPerMinute));
            for (int day = 0; day <= 1; day++)
            {
                foreach (int h in new[] { hour % 12, hour % 12 + 12 })
                {
                    DateTime candidate = now.Date.AddDays(day).AddHours(h).AddMinutes(minute);
                    DateTime wall = DateTime.SpecifyKind(candidate, DateTimeKind.Unspecified);
                    if (now.Kind != DateTimeKind.Utc && TimeZoneInfo.Local.IsInvalidTime(wall))
                    {
                        if (candidate >= current) return null;
                        continue;
                    }
                    if (now.Kind != DateTimeKind.Utc && TimeZoneInfo.Local.IsAmbiguousTime(wall))
                    {
                        // Examine both instants, preserving the DST offset through storage.
                        foreach (TimeSpan offset in TimeZoneInfo.Local.GetAmbiguousTimeOffsets(wall).OrderByDescending(o => o))
                        {
                            DateTime instant = new DateTimeOffset(wall, offset).UtcDateTime;
                            if (instant >= current.ToUniversalTime()) return instant.ToLocalTime();
                        }
                        continue;
                    }
                    if (candidate >= current) return candidate;
                }
            }
            return null;
        }

        private static int Digit(char c)
        {
            if (c == '两') return 2;
            if (c == '〇') return 0;
            return "零一二三四五六七八九".IndexOf(c);
        }

        private static int ReadNumber(string text)
        {
            int numeric;
            if (int.TryParse(text.Normalize(System.Text.NormalizationForm.FormKC),
                NumberStyles.None, CultureInfo.InvariantCulture, out numeric)) return numeric;
            if (text.Length == 2 && Digit(text[0]) == 0) return Digit(text[1]);
            int ten = text.IndexOf('十');
            if (ten < 0) return text.Length == 1 ? Digit(text[0]) : -1;
            if (ten > 1 || text.Length - ten > 2 || text.LastIndexOf('十') != ten) return -1;
            int tens = ten == 0 ? 1 : Digit(text[0]);
            int ones = ten == text.Length - 1 ? 0 : Digit(text[ten + 1]);
            return tens >= 0 && ones >= 0 ? tens * 10 + ones : -1;
        }

        private static string Part(Match match, string name)
        {
            return match == null ? "" : match.Groups[name].Value;
        }

        private static int DateNumber(Match match, params string[] names)
        {
            foreach (string name in names)
            {
                string part = Part(match, name);
                if (part.Length > 0) return ReadNumber(part);
            }
            return -1;
        }

        private static int Month(Match day)
        {
            int month = EnglishTime.MonthNumber(Part(day, "enMonth") + Part(day, "monthLast"));
            return month > 0 ? month : DateNumber(day, "month", "isoMonth", "longMonth");
        }

        private static DateTime? CalendarDate(Match match, DateTime today)
        {
            int month = Month(match);
            int day = DateNumber(match, "day", "isoDay", "longDay", "enDayOfMonth", "dayFirst");
            int yearNumber = DateNumber(match, "year", "isoYear", "longYear", "enYear");
            bool explicitYear = yearNumber >= 0;
            int firstYear = explicitYear ? yearNumber : today.Year;
            if (firstYear < 1 || month < 1 || month > 12 || day < 1) return null;
            int lastYear = explicitYear ? firstYear : Math.Min(9999, firstYear + 8);
            for (int year = firstYear; year <= lastYear; year++)
            {
                if (day > DateTime.DaysInMonth(year, month)) continue;
                DateTime date = new DateTime(year, month, day, 0, 0, 0, today.Kind);
                if (explicitYear || date >= today) return date;
            }
            return null;
        }

        private static string JoinTitle(string left, string right)
        {
            string a = left.TrimEnd();
            string b = right.TrimStart();
            if (a.Length == 0 || b.Length == 0) return a + b;
            char last = a[a.Length - 1], first = b[0];
            if ("，,；;".Contains(last) && "，,；;".Contains(first)) b = b.Substring(1);
            bool space = last < 128 && char.IsLetterOrDigit(last) && first < 128 && char.IsLetterOrDigit(first);
            return a + (space ? " " : "") + b;
        }

        private static string ItemTitle(string original, IEnumerable<Match> fragments)
        {
            string title = "";
            int offset = 0;
            foreach (Match span in fragments.OrderBy(m => m.Index))
            {
                title = JoinTitle(title, original.Substring(offset, span.Index - offset));
                title = Regex.Replace(title, @"(?:安排在|定于|定在|改到|提醒我|(?<!现)在|(?i:\b(?:at|on)))\s*$", "");
                offset = span.Index + span.Length;
            }
            string suffix = Regex.Replace(original.Substring(offset), @"^\s*(?:的(?=\S)|提醒我)\s*", "");
            title = Regex.Replace(JoinTitle(title, suffix), @"^[\s，,。；;]+|[\s，,。；;]+$", "");
            title = Regex.Replace(title, @"^(?:请)?提醒我\s*", "");
            title = Regex.Replace(title, @"^[\s，,。；;]+|[\s，,。；;]+$", "");
            title = Regex.Replace(title, @"(?i)^(?:please\s+)?remind\s+me\b(?:\s+to\b)?[\s,]*", "");
            return title == "请" ? "" : title;
        }

        private static CaptureResult Timed(string title, DateTime due)
        {
            return new CaptureResult(title, due, title.Length == 0 ? "还差事项名称，例如「开会」" : null);
        }

        public static CaptureResult Parse(string input, DateTime now)
        {
            string original = (input ?? "").Trim();
            Match[] durations = TimePattern.Matches(original).Cast<Match>()
                .Where(m => m.Groups["zhIntro"].Success || m.Groups["zhAfter"].Success ||
                                m.Groups["enIntro"].Success || m.Groups["enAfter"].Success).ToArray();
            Match[] days = DatePattern.Matches(original).Cast<Match>().Where(d =>
                !durations.Any(m => d.Index < m.Index + m.Length && m.Index < d.Index + d.Length)).ToArray();
            Match[] periods = PeriodPattern.Matches(original).Cast<Match>().Where(periodMatch =>
                !periodMatch.Groups["trailingPeriod"].Success || days.Any(dateMatch =>
                {
                    int end = dateMatch.Index + dateMatch.Length;
                    return end <= periodMatch.Index && string.IsNullOrWhiteSpace(original.Substring(end, periodMatch.Index - end));
                })).ToArray();
            char[] masked = original.ToCharArray();
            foreach (Match token in days.Concat(periods).Concat(durations))
                for (int i = token.Index; i < token.Index + token.Length; i++) masked[i] = '\uFFFC';
            string remaining = new string(masked);
            Match[] clocks = durations.Concat(TimePattern.Matches(remaining).Cast<Match>().Where(m =>
            {
                if (m.Groups["zhDuration"].Success || m.Groups["enRelative"].Success) return false;
                if (!m.Value.EndsWith("点", StringComparison.Ordinal)) return true;
                string tail = original.Substring(m.Index + m.Length);
                if (CountedWords.Any(w => tail.StartsWith(w, StringComparison.Ordinal))) return false;
                return !(m.Value == "一点" && m.Index > 0 && "写大小慢快多少好买加改差花有做吃喝留拿带存学想用".Contains(original[m.Index - 1]));
            })).ToArray();
            Match day = days.FirstOrDefault();
            if (clocks.Length == 0)
            {
                if (day != null && day.Index == 0 && Part(day, "word").Length == 0
                    && Part(day, "enDay").Length == 0 && Part(day, "enWeekday").Length == 0
                    && Part(day, "zhDays").Length == 0 && Part(day, "daysAhead").Length == 0 && Part(day, "fromDays").Length == 0
                    && Part(day, "enDayOfMonth").Length == 0 && Part(day, "dayFirst").Length == 0)
                    return new CaptureResult(original, error: "请在日期后补上时间，或点日历选择");
                return new CaptureResult(original);
            }
            if (clocks.Length != 1 || days.Length > 1 || periods.Length > 1 || ShortRange.IsMatch(original))
                return new CaptureResult(original, error: Ambiguous);
            if (InvalidDayOffset.IsMatch(original) || VagueDay.IsMatch(remaining))
                return new CaptureResult(original, error: "日期不够明确，请点日历选择具体日期");
            Match clock = clocks[0];
            string title = ItemTitle(original, days.Concat(periods).Concat(clocks));
            string word = Part(day, "word");
            bool thisPeriod = Part(periods.FirstOrDefault(), "thisPeriod").Length > 0;
            if (thisPeriod && day != null) return new CaptureResult(original, error: Ambiguous);
            string period = periods.Length == 0 ? "" : periods[0].Value;
            string englishDay = Part(day, "enDay").ToLowerInvariant();
            switch ((Part(periods.FirstOrDefault(), "qualifiedPeriod") + Part(periods.FirstOrDefault(), "adjacentPeriod") +
                Part(periods.FirstOrDefault(), "trailingPeriod")).ToLowerInvariant())
            {
                case "morning": period = "上午"; break;
                case "afternoon": period = "下午"; break;
                case "evening": period = "晚上"; break;
            }
            try
            {
                bool englishRelative = clock.Groups["enRelative"].Success;
                if (clock.Groups["zhDuration"].Success || englishRelative)
                {
                    if (day != null || period.Length > 0) return new CaptureResult(original, error: Ambiguous);
                    int duration = (clock.Value.Contains("半") || clock.Groups["enHalf"].Success || clock.Groups["enMixedHalf"].Success) ? 30 : 0;
                    if (clock.Groups["enQuarter"].Success) duration += 15;
                    foreach (string name in new[] { "hours", "extra", "minutes", "zhQuarters", "enHours", "enExtra", "enMinutes" })
                    {
                        if (!clock.Groups[name].Success) continue;
                        int n = englishRelative ? EnglishTime.Quantity(Part(clock, name)) : ReadNumber(Part(clock, name));
                        bool hours = name == "hours" || name == "enHours";
                        int multiplier = hours ? 60 : name == "zhQuarters" ? 15 : 1;
                        if (n < 0 || n > (int.MaxValue - duration) / multiplier)
                            return new CaptureResult(original, error: "时长超出了支持范围，请另选时间");
                        duration += n * multiplier;
                    }
                    if (duration < 1) return new CaptureResult(original, error: "请输入大于零的时长");
                    // Elapsed hours are absolute durations, including across changes to the local UTC offset.
                    DateTime relative = now.Kind == DateTimeKind.Local
                        ? now.ToUniversalTime().AddMinutes(duration).ToLocalTime() : now.AddMinutes(duration);
                    return Timed(title, relative);
                }
                if (clock.Value.EndsWith(":", StringComparison.Ordinal) || clock.Value.EndsWith("：", StringComparison.Ordinal))
                    return new CaptureResult(original, error: "请补全时间，例如 09:30 开会");
                string fixedTime = Part(clock, "fixed").ToLowerInvariant();
                string meridiem = Part(clock, "meridiem").ToLowerInvariant();
                string rawHour = Part(clock, "hour") + Part(clock, "enHour") + Part(clock, "atHour");
                int hour = fixedTime == "noon" ? 12 : fixedTime == "midnight" ? 0 : ReadNumber(rawHour);
                string minuteText = Part(clock, "minute") + Part(clock, "spoken") + Part(clock, "enMinute") + Part(clock, "atMinute");
                int minute = minuteText.Length == 0 ? 0 : ReadNumber(minuteText);
                if (clock.Groups["half"].Success) minute = 30;
                if (clock.Groups["quarter"].Success) minute = 15 * ReadNumber(Part(clock, "quarter"));
                string implied = englishDay == "tonight" ? "晚上" : word == "明早" || word == "今早" ? "早上" : word == "明晚" || word == "今晚" ? "晚上" : "";
                if (implied.Length > 0 && period.Length > 0) return new CaptureResult(original, error: Ambiguous);
                if (period.Length == 0) period = implied;
                if (minute < 0 || minute > 59 || hour < 0 || hour > 23 || (period.Length > 0 && hour > 12))
                    return new CaptureResult(original, error: "请检查时间，可写成 14:30 开会");
                bool bareAt = clock.Groups["atHour"].Success && !clock.Value.Contains(":");
                bool spokenAt = bareAt && EnglishTime.EndOfClockClause.IsMatch(original.Substring(clock.Index + clock.Length));
                bool paddedHour = rawHour.Length > 1 && "0０零〇".Contains(rawHour[0]);
                if (day == null && period.Length == 0 && hour >= 1 && hour <= 12 && !paddedHour &&
                    (clock.Value.Contains("点") || clock.Value.Contains("點") || spokenAt))
                {
                    DateTime? next = NextSpokenClock(hour, minute, now);
                    return next.HasValue ? Timed(title, next.Value) : new CaptureResult(original, error: SkippedTime);
                }
                if (bareAt && period.Length == 0 && hour >= 1 && hour <= 12)
                    return new CaptureResult(original, error: "请补全时间，例如 09:30 开会");
                bool afternoon = period == "下午" || period == "晚上" || period == "傍晚";
                // Midnight specified as part of an evening closes the named day.
                bool eveningMidnight = period == "晚上" && (hour == 12 || fixedTime == "midnight");
                if (eveningMidnight)
                {
                    if (fixedTime == "noon" || meridiem.StartsWith("p", StringComparison.Ordinal))
                        return new CaptureResult(original, error: Ambiguous);
                    hour = 0;
                }
                else if (meridiem.Length > 0)
                {
                    if (hour < 1 || hour > 12) return new CaptureResult(original, error: "请检查时间，可写成 14:30 开会");
                    bool pm = meridiem[0] == 'p';
                    if (period.Length > 0 && period != "中午" && afternoon != pm) return new CaptureResult(original, error: Ambiguous);
                    hour = hour % 12 + (pm ? 12 : 0);
                }
                else if (fixedTime.Length == 0)
                {
                    if (afternoon && hour < 12) hour += 12;
                    if (period == "中午" && hour >= 1 && hour <= 10) hour += 12;
                    if ((period == "凌晨" || period == "上午" || period == "早上") && hour == 12) hour = 0;
                }

                DateTime date = now.Date;
                bool bareWeekday = false;
                if (Month(day) >= 0)
                {
                    DateTime? parsed = CalendarDate(day, date);
                    if (!parsed.HasValue) return new CaptureResult(original, error: "请检查月、日，或点日历选日期");
                    date = parsed.Value;
                }
                else if (Part(day, "weekday").Length > 0 || Part(day, "enWeekday").Length > 0)
                {
                    string week = Part(day, "week") + Part(day, "enWeek").ToLowerInvariant();
                    int weekday = EnglishTime.WeekdayIndex(Part(day, "enWeekday"));
                    if (weekday < 0) weekday = "一二三四五六日".IndexOf(Part(day, "weekday").Replace('天', '日'), StringComparison.Ordinal);
                    int offset = weekday - ((int)date.DayOfWeek + 6) % 7;
                    bareWeekday = week.Length == 0 || week == "周" || week == "星期" || week == "礼拜";
                    if (week == "next" || week.StartsWith("下", StringComparison.Ordinal) || (bareWeekday && offset < 0)) offset += 7;
                    if (week.StartsWith("下下", StringComparison.Ordinal)) offset += 7;
                    if (week == "last") offset -= 7;
                    date = date.AddDays(offset);
                }
                else if (Part(day, "zhDays").Length > 0 || Part(day, "daysAhead").Length > 0 || Part(day, "fromDays").Length > 0)
                {
                    string zhDays = Part(day, "zhDays");
                    int offset = zhDays.Length > 0 ? ReadNumber(zhDays) : EnglishTime.Quantity(Part(day, "daysAhead") + Part(day, "fromDays"));
                    string unit = Part(day, "zhDayUnit") + Part(day, "daysUnit") + Part(day, "fromDayUnit");
                    int multiplier = unit == "天" || unit.StartsWith("day", StringComparison.OrdinalIgnoreCase) ? 1 : 7;
                    if (offset < 0 || offset > 3652058 / multiplier) return new CaptureResult(original, error: "日期超出了支持范围，请另选日期");
                    date = date.AddDays(offset * multiplier);
                }
                else if (word.Length > 0 || englishDay.Length > 0)
                {
                    int offset = word == "大后天" ? 3 : word == "后天" ? 2 : word.StartsWith("明", StringComparison.Ordinal) ? 1 : 0;
                    if (englishDay == "yesterday") offset = -1;
                    if (englishDay == "tomorrow") offset = 1;
                    if (englishDay.Contains("after")) offset = 2;
                    date = date.AddDays(offset);
                }
                if (eveningMidnight) date = date.AddDays(1);
                if (date == now.Date && hour * 60 + minute < now.Hour * 60 + now.Minute && ((day == null && !thisPeriod) || bareWeekday))
                    date = date.AddDays(bareWeekday ? 7 : 1);
                DateTime due = date.AddHours(hour).AddMinutes(minute);
                if (due.Kind != DateTimeKind.Utc && TimeZoneInfo.Local.IsInvalidTime(DateTime.SpecifyKind(due, DateTimeKind.Unspecified)))
                    return new CaptureResult(original, error: SkippedTime);
                return Timed(title, due);
            }
            catch (ArgumentOutOfRangeException)
            {
                return new CaptureResult(original, error: "日期超出了支持范围，请另选日期");
            }
        }

        public static string Stamp(DateTime due, DateTime now)
        {
            int days = (due.Date - now.Date).Days;
            string date;
            switch (days)
            {
                case -1: date = "昨天"; break;
                case 0: date = "今天"; break;
                case 1: date = "明天"; break;
                case 2: date = "后天"; break;
                default: date = due.ToString(due.Year == now.Year ? "M月d日" : "yyyy年M月d日", CultureInfo.InvariantCulture); break;
            }
            return date + " " + due.ToString("HH:mm", CultureInfo.InvariantCulture);
        }
    }
}
