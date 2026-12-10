using System;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;

namespace ReTime
{
    internal static class WindowsModelChecks
    {
        private static int count;
        private static void Check(bool ok, string description)
        {
            if (!ok) throw new InvalidOperationException(description);
            count++;
        }
        private static DateTime At(int y, int m, int d, int h, int min, int s = 0)
        {
            return new DateTime(y, m, d, h, min, s, DateTimeKind.Local);
        }
        private static void Expect(string text, string title, DateTime? expected, DateTime now)
        {
            var parsed = Agenda.Parse(text, now);
            Check(parsed.Title == title && parsed.Due == expected && parsed.Error == null,
                "Unexpected parse for " + text + ": " + parsed.Title + " / " + parsed.Due + " / " + parsed.Error);
        }
        private static void Parser()
        {
            var now = At(2026,12,31,14,10,25);

            var afternoon = At(2026, 12, 3, 16, 41);
            Expect("5点开会", "开会", At(2026, 12, 3, 17, 0), afternoon);
            Expect("五点半开会", "开会", At(2026, 12, 3, 17, 30), afternoon);
            Expect("５點一刻开会", "开会", At(2026, 12, 3, 17, 15), afternoon);
            Expect("4点开会", "开会", At(2026, 12, 4, 4, 0), afternoon);
            Expect("十二点开会", "开会", At(2026, 12, 4, 0, 0), afternoon);
            Expect("十二点半午餐", "午餐", At(2026, 12, 3, 12, 30), At(2026, 12, 3, 11, 35));
            Expect("5点开会", "开会", At(2026, 12, 3, 5, 0), At(2026, 12, 3, 4, 41));
            Expect("十一点开会", "开会", At(2027, 1, 1, 11, 0), At(2026, 12, 31, 23, 10));
            Expect("四点四十一分开会", "开会", At(2026, 12, 3, 16, 41), At(2026, 12, 3, 16, 41, 50));
            Expect("早上5点开会", "开会", At(2026, 12, 4, 5, 0), afternoon);
            Expect("明天5点开会", "开会", At(2026, 12, 4, 5, 0), afternoon);
            Expect("今天5点开会", "开会", At(2026, 12, 3, 5, 0), afternoon);
            Expect("05:00 开会", "开会", At(2026, 12, 4, 5, 0), afternoon);
            Expect("０５点开会", "开会", At(2026, 12, 4, 5, 0), afternoon);
            Expect("17:00 开会", "开会", At(2026, 12, 3, 17, 0), afternoon);
            Expect("Meet at 5", "Meet", At(2026, 12, 3, 17, 0), afternoon);
            Expect("At 5, meet Sam", "meet Sam", At(2026, 12, 3, 17, 0), afternoon);
            Expect("Meet at 5 AM", "Meet", At(2026, 12, 4, 5, 0), afternoon);
            Expect("Meet at 5 PM", "Meet", At(2026, 12, 3, 17, 0), afternoon);
            Expect("Follow up 两周后 at noon", "Follow up", At(2027, 1, 14, 12, 0), now);
            Expect("3天后 at 3pm 写 V2", "写 V2", At(2027, 1, 3, 15, 0), now);
            Expect("今晚12点交稿", "交稿", At(2027, 1, 1, 0, 0), now);
            Expect("明晚十二点半交稿", "交稿", At(2027, 1, 2, 0, 30), now);
            Expect("Deliver tonight at midnight", "Deliver", At(2027, 1, 1, 0, 0), now);
            Expect("Deliver tonight at 12 AM", "Deliver", At(2027, 1, 1, 0, 0), now);
            Expect("九点整理文件", "整理文件", At(2026, 12, 31, 21, 0), now);
            Expect("下午三点整开会", "开会", At(2026, 12, 31, 15, 0), now);
            Expect("再过２个星期，上午九点整理周报", "整理周报", At(2027, 1, 14, 9, 0), now);
            Expect("两天后上午九点整理纪要", "整理纪要", At(2027, 1, 2, 9, 0), now);
            Expect("三周后下午三点复盘", "复盘", At(2027, 1, 21, 15, 0), now);
            Expect("再过２个星期，周报", "再过２个星期，周报", null, now);
            Expect("下下周三下午五点，回电", "回电", At(2027, 1, 13, 17, 0), now);
            Expect("Review in two weeks at 3 pm", "Review", At(2027, 1, 14, 15, 0), now);
            Expect("Call two weeks from now at noon", "Call", At(2027, 1, 14, 12, 0), now);
            Expect("回电，两天后", "回电，两天后", null, now);
            Expect("In two weeks, check the draft", "In two weeks, check the draft", null, now);
            Expect("再过半小时提醒我喝水", "喝水", At(2026, 12, 31, 14, 40, 25), now);
            Expect("一刻钟以后提醒我休息", "休息", At(2026, 12, 31, 14, 25, 25), now);
            Expect("Call in a quarter of an hour", "Call", At(2026, 12, 31, 14, 25, 25), now);
            Expect("Send draft in an hour and a half", "Send draft", At(2026, 12, 31, 15, 40, 25), now);
            Expect("Follow up in 1h30m", "Follow up", At(2026, 12, 31, 15, 40, 25), now);
            Expect("Follow up one hour and thirty minutes from now", "Follow up", At(2026, 12, 31, 15, 40, 25), now);
            Expect("Follow up an hour and a half from now", "Follow up", At(2026, 12, 31, 15, 40, 25), now);
            Expect("Follow up in an hour and a half from now", "Follow up", At(2026, 12, 31, 15, 40, 25), now);
            Expect("An hour and a half of reading", "An hour and a half of reading", null, now);
            Expect("Stretch 30 minutes from now", "Stretch", At(2026, 12, 31, 14, 40, 25), now);
            Expect("Meet in two days at 3 PM", "Meet", At(2027, 1, 2, 15, 0), now);
            Expect("Plan two days from now at noon", "Plan", At(2027, 1, 2, 12, 0), now);
            Expect("Call at 3 tomorrow afternoon", "Call", At(2027, 1, 1, 15, 0), now);
            Expect("Call at 3 pm tomorrow afternoon", "Call", At(2027, 1, 1, 15, 0), now);
            Expect("Prepare the morning report at 4 pm", "Prepare the morning report", At(2026, 12, 31, 16, 0), now);
            Expect("Meeting tomorrow at 3 pm", "Meeting", At(2027, 1, 1, 15, 0), now);
            Expect("Remind me to stretch in 30 minutes", "stretch", At(2026, 12, 31, 14, 40, 25), now);
            Expect("Call Sam on Friday at noon", "Call Sam", At(2027, 1, 1, 12, 0), now);
            Expect("Meeting tomorrow", "Meeting tomorrow", null, now);
            Expect("3:30PM check the draft", "check the draft", At(2026, 12, 31, 15, 30), now);
            Expect("At 15:00, send the email", "send the email", At(2026, 12, 31, 15, 0), now);
            Expect("on next Monday at 12 a.m. call Lee", "call Lee", At(2027, 1, 4, 0, 0), now);
            Expect("Call at midnight on Tue.", "Call", At(2027, 1, 5, 0, 0), now);
            Expect("THURSDAY at 9 AM, stand-up", "stand-up", At(2027, 1, 7, 9, 0), now);
            Expect("Today at 12 PM make lunch", "make lunch", At(2026, 12, 31, 12, 0), now);
            Expect("tomorrow morning at 8, Breakfast", "Breakfast", At(2027, 1, 1, 8, 0), now);
            Expect("this morning at 8, Breakfast", "Breakfast", At(2026, 12, 31, 8, 0), now);
            Expect("Meet tonight at 7", "Meet", At(2026, 12, 31, 19, 0), now);
            Expect("Submit on February 29th at 11:00", "Submit", At(2028, 2, 29, 11, 0), now);
            Expect("Send draft on Jan 2, 2027 at 4 PM", "Send draft", At(2027, 1, 2, 16, 0), now);
            Expect("Review on 2nd of January 2027 at noon", "Review", At(2027, 1, 2, 12, 0), now);
            Expect("Review on 2027-01-04 at 15:30", "Review", At(2027, 1, 4, 15, 30), now);
            Expect("Send the draft in an hour", "Send the draft", At(2026, 12, 31, 15, 10, 25), now);
            Expect("In two hours and 15 minutes, call Sam", "call Sam", At(2026, 12, 31, 16, 25, 25), now);
            Expect("Please remind me in half an hour to stretch", "stretch", At(2026, 12, 31, 14, 40, 25), now);
            Expect("day after  tomorrow at midnight, submit", "submit", At(2027, 1, 2, 0, 0), now);
            Expect("明天 15:00 meeting", "meeting", At(2027, 1, 1, 15, 0), now);
            Expect("明天 at 3pm 开会", "开会", At(2027, 1, 1, 15, 0), now);
            Expect("Friday 下午三点 check-in", "check-in", At(2027, 1, 1, 15, 0), now);
            Expect("🗓️ Review on Friday at 4 pm", "🗓️ Review", At(2027, 1, 1, 16, 0), now);
            Expect("Buy 3 apples", "Buy 3 apples", null, now);
            Expect("Version 2.3pm test", "Version 2.3pm test", null, now);
            Expect("Compare 3pmx and 2amps", "Compare 3pmx and 2amps", null, now);
            Expect("Review Friday's notes at 3 pm", "Review Friday's notes", At(2026, 12, 31, 15, 0), now);
            foreach (string text in new[] {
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
            }) Check(Agenda.Parse(text, now).Error != null, "Ambiguous or invalid time: " + text);
            Expect("15:00 开会","开会",At(2026,12,31,15,0),now);
            Expect("17:30工作","工作",At(2026,12,31,17,30),now);
            Expect("　今天 下午3点半，开会　","开会",At(2026,12,31,15,30),now);
            Expect("下午三点半开会","开会",At(2026,12,31,15,30),now);
            Expect("下午三点一对一沟通","一对一沟通",At(2026,12,31,15,0),now);
            Expect("明天上午十点十五分复盘","复盘",At(2027,1,1,10,15),now);
            Expect("明天 上午9点工作","工作",At(2027,1,1,9,0),now);
            Expect("后天下午2点15分，工作","工作",At(2027,1,2,14,15),now);
            Expect("明早８：０５开会","开会",At(2027,1,1,8,5),now);
            Expect("１５：３０，工作","工作",At(2026,12,31,15,30),now);
            Expect("00:01 开会","开会",At(2027,1,1,0,1),now);
            Expect("9:30开会","开会",At(2027,1,1,9,30),now);
            Expect("今天 09:00 工作","工作",At(2026,12,31,9,0),now);
            Expect("14:10 开会","开会",At(2026,12,31,14,10),now);
            Expect("开会","开会",null,now);
            Expect("确认 15:00 的会议","确认会议",At(2026,12,31,15,0),now);
            Expect("开会，明天下午三点","开会",At(2027,1,1,15,0),now);
            Expect("提醒我明天下午三点开会","开会",At(2027,1,1,15,0),now);
            Expect("明天下午开会，三点开始","开会，开始",At(2027,1,1,15,0),now);
            Expect("先在明天 09:30 和同事核对报价","先和同事核对报价",At(2027,1,1,9,30),now);
            Expect("带  A 稿明早八点去评审","带  A 稿去评审",At(2027,1,1,8,0),now);
            Expect("Review 15:00 proposal","Review proposal",At(2026,12,31,15,0),now);
            Expect("下周三三点回电","回电",At(2027,1,6,3,0),now);
            Expect("同客户开会下星期一上午九点零五分","同客户开会",At(2027,1,4,9,5),now);
            Expect("开会定在今晚八点一刻","开会",At(2026,12,31,20,15),now);
            Expect("提案 12/31 23:00","提案",At(2026,12,31,23,0),now);
            Expect("交报价 2027-01-02 11:00","交报价",At(2027,1,2,11,0),now);
            Expect("2027/01/02 上午九点核对清单","核对清单",At(2027,1,2,9,0),now);
            Expect("半小时后提醒我喝水","喝水",At(2026,12,31,14,40,25),now);
            Expect("請交稿，十五分钟后","請交稿",At(2026,12,31,14,25,25),now);
            Expect("喝水安排在一个半小时后","喝水",At(2026,12,31,15,40,25),now);
            Expect("一小时二十分钟后打电话","打电话",At(2026,12,31,15,30,25),now);
            Expect("十分钟后天气转晴","天气转晴",At(2026,12,31,14,20,25),now);
            Expect("写一点代码","写一点代码",null,now);
            Expect("封面改大一点","封面改大一点",null,now);
            Expect("一点建议","一点建议",null,now);
            Expect("整理三个重点","整理三个重点",null,now);
            Expect("明天下午开会","明天下午开会",null,now);
            Expect("整理版本 2.3.1 的需求","整理版本 2.3.1 的需求",null,now);
            Expect("Review 方案 #23","Review 方案 #23",null,now);
            foreach (string text in new[] { "会议 9:00 到 11:00", "讨论时间是下午三到五点", "十分钟后或半小时后交稿", "下周一或周三九点开会", "周末下午三点约饭", "交报价 2027-02-30 11:00", "资料 14:70", "提醒我明天下午三点", "请在明天 9:00 提醒我" })
                Check(Agenda.Parse(text, now).Error != null, "Ambiguous time or missing title accepted: " + text);
            Expect("周五 15:00 开会","开会",At(2027,1,1,15,0),now);
            Expect("周四 09:00 开会","开会",At(2027,1,7,9,0),now);
            Expect("12月3日 9:00 开会","开会",At(2027,12,3,9,0),now);
            Expect("下周一上午九点复盘","复盘",At(2027,1,4,9,0),now);
            Expect("2月29日9:00 开会","开会",At(2028,2,29,9,0),now);
            Expect("明早八点开会","开会",At(2028,2,29,8,0),At(2028,2,28,23,59));
            Expect("后天 00:00 工作","工作",At(2026,3,2,0,0),At(2026,2,28,23,59));
            Expect("00:00 开会","开会",At(2027,1,1,0,0),At(2026,12,31,23,59));
            Expect("２０２７年１月３日早上八点提交Ａ稿","提交Ａ稿",At(2027,1,3,8,0),now);
            foreach (string text in new[] {"2月30日 9:00 例会","2026年2月29日9:00开会","12月3号开会",
                        "24:00 开会","16:60 工作","15点80分 开会","14:300 开会","9: 开会","下午14点开发"})
            {
                var parsed = Agenda.Parse(text, now);
                Check(parsed.Error != null && !parsed.Due.HasValue, "Invalid time accepted: " + text);
            }
            Check(Agenda.Parse("15:00",now).Error != null, "Missing timed title");
            Check(Agenda.Parse("明天下午3点半",now).Error != null, "Missing Chinese timed title");
            Check(Agenda.Stamp(At(2027,1,1,9,0),now) == "明天 09:00","Next year relative day label");
            Check(Agenda.Stamp(At(2027,12,3,9,0),now) == "2027年12月3日 09:00","Explicit year label");
        }

        private static void Storage(string directory)
        {
            var now = At(2026,12,2,13,0).AddTicks(1234567);
            Func<DateTime> clock = () => now;
            var store = new ReTimeStore(directory, clock);
            Check(store.Settings.Placement == "top" && !store.CanUndo, "Fresh defaults");
            var prefs = store.Settings;
            prefs.Draft = "明天 9:"; prefs.Placement = "bottom"; prefs.X = -230;
            prefs.Folded = true; prefs.Side = "left"; prefs.Opacity = 53;
            store.SaveSettings(prefs);
            prefs.Draft = "detached";
            Check(store.Settings.Draft != prefs.Draft, "Mutable preference escaped");
            store.Add("无时间", null);
            store.Add("明天", now.AddDays(1));
            store.Add(" 已到点 ", now.AddMinutes(-10));
            Check(store.Pending.Select(i => i.Title).SequenceEqual(new[] {"已到点","明天","无时间"}), "Pending order");
            Guid first = store.Pending.First().Id;
            Guid other = store.Pending.Last().Id;
            Check(store.Due(now).Single().Id == first, "Alert candidates");
            Guid future = store.Pending.Single(i => i.Title == "明天").Id;
            store.Acknowledge(future);
            Check(store.Due(now.AddDays(1)).Any(i => i.Id == future), "A stale notice silenced a future occurrence");
            store.Edit(other, "工作", null);
            store.Acknowledge(first);
            Check(store.Undo() && store.Due(now).Count == 0, "Unrelated undo repeated an acknowledged alert");
            var reopened = new ReTimeStore(directory, clock);
            Check(!reopened.CanUndo && reopened.Due(now).Count == 0 && reopened.Pending.Count == 3, "Restart reminders");
            Check(reopened.Pending.First().CreatedAt == now && reopened.Pending.First().Due == now.AddMinutes(-10),
                "Local instant or subsecond precision was lost");
            Check(reopened.Settings.Placement == "bottom" && reopened.Settings.Opacity == 53 && reopened.Settings.Folded
                && reopened.Settings.Side == "left" && reopened.Settings.X == -230 && reopened.Settings.Draft == "明天 9:", "Restart preferences");
            store.Edit(first, "开会", now);
            Check(store.Due(now).Single().Id == first, "Editing to a new time must re-arm alert");
            store.Snooze(first,10);
            Check(store.Due(now).Count == 0 && store.Due(now.AddMinutes(10)).Single().Id == first,"Snooze");
            store.Toggle(first);
            Check(store.Completed.Single().Id == first && store.Due(now.AddDays(2)).All(i => i.Id != first), "Complete");
            store.Toggle(first);
            Check(store.Completed.Count == 0 && store.Pending.Any(i => i.Id == first),"Restore");
            store.Remove(first);
            Check(store.Pending.Count == 2 && store.Undo() && store.Pending.Count == 3, "Undo removal");
            store.Pending[0].Title = "snapshot";
            Check(store.Pending.All(i => i.Title != "snapshot"), "Reminder snapshots must be detached");
            bool stale = false;
            try { reopened.Add("冲突",null); } catch (IOException) { stale = true; }
            Check(stale && reopened.Pending.Count == store.Pending.Count && reopened.Pending.Any(i => i.Title == "开会"),"Conflict refresh");
            reopened.Add("重试",null);
            string data = Path.Combine(directory,"reminders.json");
            byte[] before = File.ReadAllBytes(data);
            using (var held = new FileStream(Path.Combine(directory,".write-lock"),FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None))
            {
                bool locked = false;
                try { reopened.Remove(first); } catch (IOException) { locked = true; }
                Check(locked && File.ReadAllBytes(data).SequenceEqual(before) && reopened.Pending.Any(i => i.Id == first),
                    "Interrupted or concurrent write changed state");
            }
            prefs = reopened.Settings;
            prefs.Placement = "unknown"; prefs.Opacity = 101; prefs.Side = "bogus";
            reopened.SaveSettings(prefs);
            Check(reopened.Settings.Placement == "top" && reopened.Settings.Opacity == 100 && reopened.Settings.Side == "right",
                "Recover from invalid settings");
            for (int i = 0; i < 21; i++) reopened.Add("事项"+i,null);
            int undoCount = 0;
            while (reopened.Undo()) undoCount++;
            Check(undoCount==20,"Undo history bound");
            File.WriteAllText(data,"{bad-data");
            bool corrupt = false;
            try { new ReTimeStore(directory); } catch (SerializationException) { corrupt = true; }
            catch (InvalidDataException) { corrupt = true; }
            Check(corrupt && File.ReadAllText(data)=="{bad-data","Damaged file must be preserved");
        }

        private static void CaptureModes(string directory)
        {
            var now=At(2026,12,3,9,0);
            Func<DateTime> clock=()=>now;
            Directory.CreateDirectory(directory);
            var legacyId=Guid.NewGuid();
            string instant=now.ToUniversalTime().ToString("o");
            File.WriteAllText(Path.Combine(directory,"reminders.json"),"[{\"Id\":\""+legacyId+"\",\"Title\":\"旧提醒\",\"CreatedAt\":\""+instant+"\",\"Due\":\""+instant+"\"}]");
            File.WriteAllText(Path.Combine(directory,"settings.json"),"{}");
            var store=new ReTimeStore(directory,clock);
            Check(!store.Settings.QuietByDefault && store.Due(now).Single().Id==legacyId,"Legacy data keeps reminder mode");
            Check(store.Settings.Language==UiLanguage.Chinese,"Existing installations keep Chinese");
            Check(UiLanguage.InitialLanguage(new System.Globalization.CultureInfo("zh-TW"))==UiLanguage.Chinese &&
                UiLanguage.InitialLanguage(new System.Globalization.CultureInfo("en-GB"))==UiLanguage.English &&
                new DeskPreferences().Language==UiLanguage.SystemLanguage,"Default display language follows the system");

            var settings=store.Settings;
            settings.Language=UiLanguage.English; settings.QuietByDefault=true; store.SaveSettings(settings);
            DateTime planned=now.AddMinutes(-5);
            store.Add("安静事项",planned);
            store.Add("没有时间",null,false);
            var quiet=store.Pending.First();
            Check(quiet.IsQuiet && quiet.Due==planned,"Quiet items must retain their time and order");
            Check(store.Due(now).Single().Id==legacyId,"Only the existing reminder should fire");
            store.Snooze(quiet.Id,10);
            store.Acknowledge(quiet.Id);
            Check(store.Pending.First().Due==planned && store.Pending.First().AcknowledgedFor==null,
                "An obsolete alert action must not alter a quiet item");
            var reopened=new ReTimeStore(directory,clock);
            Check(reopened.Settings.Language==UiLanguage.English && reopened.Settings.QuietByDefault && reopened.Pending.First().IsQuiet && reopened.Due(now).Single().Id==legacyId,
                "Restart must preserve a quiet default and individual alert eligibility");

            store.Edit(quiet.Id,"已改名",planned);
            Check(store.Pending.First().IsQuiet,"Editing a title silently changed the item mode");
            store.Edit(quiet.Id,"已改名",planned,false);
            Check(store.Due(now).Any(i=>i.Id==quiet.Id),"Enabling reminders on a timed item must schedule it");
            store.Acknowledge(quiet.Id);
            store.Edit(quiet.Id,"已改名",planned,true);
            Check(store.Undo() && !store.Pending.First().IsQuiet && store.Due(now).All(i=>i.Id!=quiet.Id),
                "Undoing a mode change must restore the previous dismissal");
            store.Edit(legacyId,"旧提醒",now,true);
            Check(store.Due(now).Count==0,"Switching a due item to quiet must withdraw its alert");
            store.Edit(legacyId,"旧提醒",now,false);
            Check(store.Due(now).Single().Id==legacyId && store.Settings.QuietByDefault,
                "Enabling one item must not change the default for new items");
        }

        public static int Main()
        {
            string path = Path.Combine(Path.GetTempPath(),"ReTime-model-" + Guid.NewGuid().ToString("N"));
            try
            {
                Parser();
                Storage(path);
                CaptureModes(Path.Combine(path,"modes"));
                Console.WriteLine("Windows reminder model: " + count + " checks passed");
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error); return 1; }
            finally { if (Directory.Exists(path)) Directory.Delete(path,true); }
        }
    }
}
