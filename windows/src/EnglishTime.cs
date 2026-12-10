using System;
using System.Text.RegularExpressions;

namespace ReTime
{
    // English tokens feed the same calendar and ambiguity rules as Chinese input.
    internal static class EnglishTime
    {
        private const string Start =
            @"(?<![A-Za-z0-9_.．])";
        private const string End =
            @"(?![A-Za-z0-9_’'])";
        private const string Weekday =
            @"mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs(?:day)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?";
        private const string Month =
            @"jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?";
        private const string Count =
            @"(?:[0-9]+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty)";
        private const string DayWord =
            @"(?<enDay>(?:the\s+)?day\s+after\s+tomorrow|tomorrow|today|tonight|yesterday)";
        private const string DayOffset =
            @"(?:in\s+(?<daysAhead>" + Count + @")\s+(?<daysUnit>days?|weeks?)|(?<fromDays>" + Count + @")\s+(?<fromDayUnit>days?|weeks?)\s+from\s+now)";
        private const string WeekDayName =
            @"(?:(?<enWeek>next|this|last)\s+)?(?<enWeekday>" + Weekday + @")\.?";
        private const string MonthDate =
            @"(?:(?<enMonth>" + Month + @")\.?\s+(?<enDayOfMonth>[0-9]{1,2})(?:st|nd|rd|th)?|(?<dayFirst>[0-9]{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(?<monthLast>" + Month + @")\.?)(?:,?\s+(?<enYear>[0-9]{4}))?";
        internal const string Date =
            @"(?i:" + Start + @"(?:on\s+)?(?:" + DayWord + @"|" + DayOffset + @"|" + WeekDayName + @"|" + MonthDate + @")" + End + @")";
        private const string Hours =
            @"(?:hours?|hrs?|h)";
        private const string Minutes =
            @"(?:minutes?|mins?|m)";
        private const string HourDuration =
            @"(?<enHours>" + Count + @")\s*" + Hours + @"(?:(?:\s+(?:and\s+)?|(?=[0-9]))(?<enExtra>" + Count + @")\s*" + Minutes + @"|\s+and\s+(?<enMixedHalf>a\s+half))?";
        private const string Duration =
            @"(?<enRelative>(?<enIntro>in\s+)?(?:(?<enHalf>half\s+(?:an?\s+)?hour)|(?<enQuarter>(?:a|one)\s+quarter\s+(?:of\s+an?\s+)?hour)|" + HourDuration + @"|(?<enMinutes>" + Count + @")\s*" + Minutes + @")(?<enAfter>\s+from\s+now)?)";
        private const string AmOrPm =
            @"[ap]\.?m\.?";
        private const string TwelveHour =
            @"(?<enHour>[0-9]+)(?::(?<enMinute>[0-9]+))?\s*(?<meridiem>" + AmOrPm + @")";
        internal const string Clock =
            @"(?i:" + Start + @"(?:" + Duration + @"|(?:at\s+)?(?:" + TwelveHour + @"|(?<fixed>noon|midnight))|at\s+(?<atHour>[0-9]+)(?::(?<atMinute>[0-9]*))?)" + End + @")";
        internal const string Period =
            @"(?i:" + Start + @"(?:(?:in\s+the|(?<thisPeriod>this))\s+(?<qualifiedPeriod>morning|afternoon|evening)|(?<adjacentPeriod>morning|afternoon|evening)(?=\s+(?:at\s+)?[0-9])|(?<trailingPeriod>morning|afternoon|evening))" + End + @")";
        private const string RangeJoin =
            @"\s*(?:[-–—~]|to|or)\s*";
        // Bare “at 5” must end a clause, as in “meet at 5” or “at 5, meet Sam”.
        internal static readonly Regex EndOfClockClause = new Regex(@"^\s*(?:$|[,，;；]|[.!?。！？]\s*$)");
        internal const string ShortRange =
            @"(?i:" + Start + @"(?:(?:between\s+[0-9]{1,2}\s+and\s+|[0-9]{1,2}" + RangeJoin + @")[0-9]{1,2}(?=\s*(?:" + AmOrPm + @"|:[0-9]))|(?:[0-9]{1,2}(?::[0-9]{2})?\s*" + AmOrPm + @"|[0-9]{1,2}:[0-9]{2})" + RangeJoin + @"[0-9]{1,2}(?![0-9])))";
        internal const string VagueDate =
            @"(?i:" + Start + @"(?:(?:this|next|last)\s+(?:weekend|week|month|year)|(?:this\s+)?weekend|(?:in|after)\s+" + Count + @"\s+(?:days?|weeks?|months?))" + End + @")";

        private static readonly string[] Months = { "jan","feb","mar","apr","may","jun","jul","aug","sep","oct","nov","dec" };
        private static readonly string[] Weekdays = { "mon","tue","wed","thu","fri","sat","sun" };
        private static readonly string[] Numbers = { "", "one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve" };

        internal static int MonthNumber(string token)
        {
            return token.Length < 3 ? -1 : Array.IndexOf(Months, token.Substring(0,3).ToLowerInvariant()) + 1;
        }

        internal static int WeekdayIndex(string token)
        {
            return token.Length < 3 ? -1 : Array.IndexOf(Weekdays, token.Substring(0,3).ToLowerInvariant());
        }

        internal static int Quantity(string token)
        {
            switch (token.ToLowerInvariant())
            {
                case "a": case "an": return 1;
                case "fifteen": return 15;
                case "twenty": return 20;
                case "thirty": return 30;
            }
            int numeric;
            if (int.TryParse(token, System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture, out numeric))
                return numeric;
            return Array.IndexOf(Numbers, token.ToLowerInvariant());
        }
    }
}
