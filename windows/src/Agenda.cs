using System;
using System.Globalization;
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
        private const string DayWord = "今天|今日|明天|明早|明晚|后天";
        private const string DayPart = "凌晨|早上|上午|中午|下午|傍晚|晚上";
        private static readonly Regex CalendarPrefix = new Regex(
            @"^(?:(?:(?<year>[0-9０-９]{4})年)?(?<month>[0-9０-９]{1,2})月(?<day>[0-9０-９]{1,2})[日号]|(?<week>本周|这周|下周|周|星期|礼拜)(?<weekday>[一二三四五六日天]))\s*");
        // Chinese minutes require 分 so that e.g. 三点一对一沟通 keeps the whole title.
        private static readonly Regex ClockPrefix = new Regex(
            @"^(?:(?<day>" + DayWord + @")\s*)?(?:(?<period>" + DayPart +
            @")\s*)?(?<hour>" + Number + @")\s*(?:[:：](?<minute>" + Number +
            @")|[点點时時](?:(?<half>半)|(?<minute>[0-9０-９]+|[零〇一二两三四五六七八九十]+(?=分))分?)?)\s*[，,]?\s*(?<title>[\s\S]*)$");
        private static readonly Regex IncompleteClock = new Regex(
            @"^(?:(?:" + DayWord + "|" + DayPart + @")\s*)*" + Number + @"\s*[:：]");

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
            int ten = text.IndexOf('十');
            if (ten < 0) return text.Length == 1 ? Digit(text[0]) : -1;
            if (ten > 1 || text.Length - ten > 2 || text.LastIndexOf('十') != ten) return -1;
            int tens = ten == 0 ? 1 : Digit(text[0]);
            int ones = ten == text.Length - 1 ? 0 : Digit(text[ten + 1]);
            return tens >= 0 && ones >= 0 ? tens * 10 + ones : -1;
        }

        private static DateTime? CalendarDate(Match match, DateTime today)
        {
            int month = ReadNumber(match.Groups["month"].Value);
            int day = ReadNumber(match.Groups["day"].Value);
            bool explicitYear = match.Groups["year"].Success;
            int firstYear = explicitYear ? ReadNumber(match.Groups["year"].Value) : today.Year;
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

        public static CaptureResult Parse(string input, DateTime now)
        {
            string original = (input ?? "").Trim();
            string text = original;
            DateTime date = now.Date;
            bool bareWeekday = false;
            Match prefix = CalendarPrefix.Match(text);
            try
            {
                if (prefix.Success)
                {
                    if (prefix.Groups["month"].Success)
                    {
                        DateTime? parsed = CalendarDate(prefix, date);
                        if (!parsed.HasValue) return new CaptureResult(original, error: "请检查月、日，或点日历选日期");
                        date = parsed.Value;
                    }
                    else
                    {
                        string week = prefix.Groups["week"].Value;
                        int weekday = "一二三四五六日".IndexOf(prefix.Groups["weekday"].Value.Replace('天', '日'));
                        int offset = weekday - ((int)date.DayOfWeek + 6) % 7;
                        bareWeekday = week == "周" || week == "星期" || week == "礼拜";
                        if (week == "下周" || (bareWeekday && offset < 0)) offset += 7;
                        date = date.AddDays(offset);
                    }
                    text = original.Substring(prefix.Length);
                }
                Match clock = ClockPrefix.Match(text);
                if (!clock.Success)
                {
                    if (IncompleteClock.IsMatch(text)) return new CaptureResult(original, error: "请补全时间，例如 09:30 开会");
                    if (prefix.Success) return new CaptureResult(original, error: "请在日期后补上时间，或点日历选择");
                    return new CaptureResult(original);
                }
                string word = clock.Groups["day"].Value;
                string period = clock.Groups["period"].Value;
                int hour = ReadNumber(clock.Groups["hour"].Value);
                int minute = clock.Groups["half"].Success ? 30 :
                    clock.Groups["minute"].Success ? ReadNumber(clock.Groups["minute"].Value) : 0;
                if (minute < 0 || minute > 59 || hour < 0 || hour > 23 ||
                    ((period.Length > 0 || word == "明早" || word == "明晚") && hour > 12))
                    return new CaptureResult(original, error: "请检查时间，可写成 14:30 开会");
                if ((period == "下午" || period == "晚上" || period == "傍晚" || word == "明晚") && hour < 12) hour += 12;
                if (period == "中午" && hour >= 1 && hour <= 10) hour += 12;
                if ((period == "凌晨" || period == "上午" || period == "早上" || word == "明早") && hour == 12) hour = 0;
                int offsetDays = word == "后天" ? 2 : word.StartsWith("明", StringComparison.Ordinal) ? 1 : 0;
                DateTime due = date.AddDays(offsetDays).AddHours(hour).AddMinutes(minute);
                if (word.Length == 0 && (now - due).TotalMinutes >= 1)
                {
                    if (bareWeekday) due = due.AddDays(7);
                    else if (!prefix.Success) due = due.AddDays(1);
                }
                if (due.Kind != DateTimeKind.Utc && TimeZoneInfo.Local.IsInvalidTime(DateTime.SpecifyKind(due, DateTimeKind.Unspecified)))
                    return new CaptureResult(original, error: "当地在夏令时切换时没有这个时刻，请另选时间");
                string title = clock.Groups["title"].Value.Trim();
                return new CaptureResult(title, due, title.Length == 0 ? "还差事项名称，例如「开会」" : null);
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
