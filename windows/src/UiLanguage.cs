using System;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Threading;

namespace ReTime
{
    internal static class UiLanguage
    {
        internal const string Chinese = "zh-Hans";
        internal const string English = "en";
        internal static readonly string SystemLanguage = InitialLanguage(CultureInfo.CurrentUICulture);
        internal static string Current { get; private set; } = SystemLanguage;
        internal static bool IsEnglish { get { return Current == English; } }

        internal static string InitialLanguage(CultureInfo language)
        {
            return language.TwoLetterISOLanguageName == "zh" ? Chinese : English;
        }

        internal static void Use(string language)
        {
            Current = language == English ? English : Chinese;
            var culture = CultureInfo.GetCultureInfo(IsEnglish ? "en-US" : "zh-CN");
            Thread.CurrentThread.CurrentUICulture = culture;
            // New Windows common controls, including the calendar dropdown, use the UI thread's locale.
            SetThreadLocale((uint)culture.LCID);
            SetThreadUILanguage((ushort)culture.LCID);
        }

        [DllImport("kernel32.dll")]
        private static extern bool SetThreadLocale(uint locale);
        [DllImport("kernel32.dll")]
        private static extern ushort SetThreadUILanguage(ushort language);

        internal static string T(string chinese, string english)
        {
            return IsEnglish ? english : chinese;
        }

        internal static string Day(DateTime date, DateTime today)
        {
            switch ((date.Date - today.Date).Days)
            {
                case -1: return T("昨天", "Yesterday");
                case 0: return T("今天", "Today");
                case 1: return T("明天", "Tomorrow");
                case 2: return T("后天", "In 2 days");
                default:
                    string format = date.Year == today.Year ? T("M月d日", "MMM d") : T("yyyy年M月d日", "MMM d, yyyy");
                    return date.ToString(format, CultureInfo.InvariantCulture);
            }
        }

        internal static string Stamp(DateTime date, DateTime today)
        {
            return Day(date, today) + " " + date.ToString("HH:mm", CultureInfo.InvariantCulture);
        }

        // Parser messages identify built-in errors. User-authored titles never go through this lookup.
        internal static string ParseError(string error)
        {
            if (!IsEnglish) return error;
            switch (error)
            {
                case "有多个可能的时间，请保留一个，或点日历选择": return "More than one time. Keep one or choose a time.";
                case "还差事项名称，例如「开会」": return "Add a task name, such as “Meeting”.";
                case "请在日期后补上时间，或点日历选择": return "Add a time or choose one in the calendar.";
                case "日期不够明确，请点日历选择具体日期": return "Choose a specific date in the calendar.";
                case "时长超出了支持范围，请另选时间": return "Time interval is too large. Choose another time.";
                case "请输入大于零的时长": return "Enter an interval greater than zero.";
                case "请补全时间，例如 09:30 开会": return "Complete the time, such as “Meeting at 09:30”.";
                case "请检查时间，可写成 14:30 开会": return "Check the time, such as “Meeting at 14:30”.";
                case "请检查月、日，或点日历选日期": return "Check the month and day, or choose a date.";
                case "当地在夏令时切换时没有这个时刻，请另选时间": return "The clock skips this local time. Choose another time.";
                case "日期超出了支持范围，请另选日期": return "This date is out of range. Choose another date.";
                default: return "Check the date and time, or select them in the calendar.";
            }
        }
    }
}
