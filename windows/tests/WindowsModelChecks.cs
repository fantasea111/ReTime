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
            Expect("确认 15:00 的会议","确认 15:00 的会议",null,now);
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

        public static int Main()
        {
            string path = Path.Combine(Path.GetTempPath(),"ReTime-model-" + Guid.NewGuid().ToString("N"));
            try
            {
                Parser();
                Storage(path);
                Console.WriteLine("Windows reminder model: " + count + " checks passed");
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error); return 1; }
            finally { if (Directory.Exists(path)) Directory.Delete(path,true); }
        }
    }
}
