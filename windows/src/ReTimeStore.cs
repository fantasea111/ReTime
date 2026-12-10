using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;

using static ReTime.UiLanguage;

namespace ReTime
{
    [DataContract]
    internal sealed class ReminderItem
    {
        [DataMember(IsRequired = true)] public Guid Id { get; internal set; }
        [DataMember(IsRequired = true)] public string Title { get; internal set; }
        [DataMember(IsRequired = true)] public DateTime CreatedAt { get; internal set; }
        [DataMember] public DateTime? Due { get; internal set; }
        [DataMember(EmitDefaultValue = false)] public bool IsQuiet { get; internal set; }
        [DataMember] public DateTime? CompletedAt { get; internal set; }
        [DataMember] internal DateTime? AcknowledgedFor { get; set; }

        internal ReminderItem Copy() { return (ReminderItem)MemberwiseClone(); }

        internal void ConvertTimes(bool utc)
        {
            Func<DateTime, DateTime> convert = value => utc ? value.ToUniversalTime() : value.ToLocalTime();
            CreatedAt = convert(CreatedAt);
            if (Due.HasValue) Due = convert(Due.Value);
            if (CompletedAt.HasValue) CompletedAt = convert(CompletedAt.Value);
            if (AcknowledgedFor.HasValue) AcknowledgedFor = convert(AcknowledgedFor.Value);
        }
    }

    [DataContract]
    internal sealed class DeskPreferences
    {
        [DataMember] public string Language { get; set; } = UiLanguage.SystemLanguage;
        [DataMember] public string Placement { get; set; } = "top";
        [DataMember] public string Side { get; set; } = "right";
        [DataMember] public int Opacity { get; set; } = 83;
        [DataMember] public bool Compact { get; set; }
        [DataMember] public bool Folded { get; set; }
        [DataMember] public int? X { get; set; }
        [DataMember] public int? Y { get; set; }
        [DataMember] public string Draft { get; set; } = "";
        [DataMember(EmitDefaultValue = false)] public bool QuietByDefault { get; set; }

        [OnDeserializing]
        private void SetDefaults(StreamingContext context)
        {
            // DataContractJsonSerializer does not run constructors/property initializers.
            Language = UiLanguage.Chinese;
            Placement = "top";
            Side = "right";
            Opacity = 83;
            Draft = "";
        }

        internal DeskPreferences Copy() { return (DeskPreferences)MemberwiseClone(); }
        internal DeskPreferences Normalized()
        {
            var copy = Copy();
            if (copy.Language != UiLanguage.English && copy.Language != UiLanguage.Chinese) copy.Language = UiLanguage.Chinese;
            if (copy.Placement != "bottom" && copy.Placement != "normal") copy.Placement = "top";
            if (copy.Side != "left") copy.Side = "right";
            copy.Opacity = Math.Max(50, Math.Min(100, copy.Opacity));
            copy.Draft = copy.Draft ?? "";
            return copy;
        }
    }

    internal sealed class ReTimeStore
    {
        private readonly string directory;
        private readonly string taskFile;
        private readonly string settingsFile;
        private readonly Func<DateTime> clock;
        private byte[] taskBytes, settingsBytes;
        private List<ReminderItem> items;
        private DeskPreferences prefs;
        private readonly List<List<ReminderItem>> history = new List<List<ReminderItem>>();

        public ReTimeStore(string directory = null, Func<DateTime> clock = null)
        {
            this.directory = directory ?? Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ReTime", "data");
            this.clock = clock ?? (() => DateTime.Now);
            taskFile = Path.Combine(this.directory, "reminders.json");
            settingsFile = Path.Combine(this.directory, "settings.json");
            taskBytes = Read(taskFile);
            settingsBytes = Read(settingsFile);
            prefs = LoadSettings(settingsBytes);
            if (settingsBytes == null && taskBytes != null) prefs.Language = UiLanguage.Chinese;
            UiLanguage.Use(prefs.Language);
            items = LoadItems(taskBytes);
        }

        public List<ReminderItem> Pending
        {
            get { return BySchedule(items.Where(i => !i.CompletedAt.HasValue)).Select(i => i.Copy()).ToList(); }
        }
        public List<ReminderItem> Completed
        {
            get
            {
                return items.Where(i => i.CompletedAt.HasValue).OrderByDescending(i => i.CompletedAt.Value.ToUniversalTime())
                    .ThenBy(i => i.Id).Select(i => i.Copy()).ToList();
            }
        }
        public DeskPreferences Settings { get { return prefs.Copy(); } }
        public bool CanUndo { get { return history.Count > 0; } }

        private static IEnumerable<ReminderItem> BySchedule(IEnumerable<ReminderItem> reminders)
        {
            return reminders.OrderBy(i => !i.Due.HasValue)
                .ThenBy(i => i.Due.HasValue ? i.Due.Value.ToUniversalTime() : DateTime.MaxValue)
                .ThenBy(i => i.CreatedAt.ToUniversalTime()).ThenBy(i => i.Id);
        }
        public List<ReminderItem> Due(DateTime now)
        {
            DateTime instant = now.ToUniversalTime();
            var due = items.Where(i => !i.CompletedAt.HasValue && !i.IsQuiet && i.Due.HasValue
                && i.Due.Value.ToUniversalTime() <= instant && !SameInstant(i.AcknowledgedFor, i.Due));
            return BySchedule(due).Select(i => i.Copy()).ToList();
        }

        // Two different instants can share the same wall-clock time when daylight saving ends.
        private static bool SameInstant(DateTime? first, DateTime? second)
        {
            return first?.ToUniversalTime() == second?.ToUniversalTime();
        }

        public void Add(string title, DateTime? due, bool? isQuiet = null)
        {
            title = CleanTitle(title);
            var updated = CopyItems(items);
            updated.Add(new ReminderItem { Id = Guid.NewGuid(), Title = title, Due = due,
                IsQuiet = isQuiet ?? prefs.QuietByDefault, CreatedAt = clock() });
            Commit(updated, true);
        }

        public void Edit(Guid id, string title, DateTime? due, bool? isQuiet = null)
        {
            title = CleanTitle(title);
            var updated = CopyItems(items);
            var item = Find(updated, id);
            bool quiet = isQuiet ?? item.IsQuiet;
            bool sameTime = SameInstant(item.Due, due);
            if (item.Title == title && sameTime && item.IsQuiet == quiet) return;
            if (!sameTime || item.IsQuiet != quiet) item.AcknowledgedFor = null;
            item.Title = title;
            item.Due = due;
            item.IsQuiet = quiet;
            Commit(updated, true);
        }

        public void Toggle(Guid id)
        {
            var updated = CopyItems(items);
            var item = Find(updated, id);
            item.CompletedAt = item.CompletedAt.HasValue ? (DateTime?)null : clock();
            Commit(updated, true);
        }

        public void Snooze(Guid id, int minutes)
        {
            if (minutes <= 0) throw new ArgumentOutOfRangeException("minutes");
            var updated = CopyItems(items);
            var item = Find(updated, id);
            if (item.CompletedAt.HasValue || item.IsQuiet) return;
            item.Due = clock().ToUniversalTime().AddMinutes(minutes).ToLocalTime();
            item.AcknowledgedFor = null;
            Commit(updated, true);
        }

        public void Remove(Guid id)
        {
            var updated = CopyItems(items);
            updated.Remove(Find(updated, id));
            Commit(updated, true);
        }

        public void Acknowledge(Guid id)
        {
            var updated = CopyItems(items);
            var item = Find(updated, id);
            if (item.IsQuiet || !item.Due.HasValue || item.Due.Value.ToUniversalTime() > clock().ToUniversalTime() || item.CompletedAt.HasValue ||
                SameInstant(item.AcknowledgedFor, item.Due)) return;
            item.AcknowledgedFor = item.Due;
            Commit(updated, false);
        }

        public bool Undo()
        {
            if (!CanUndo) return false;
            var previous = CopyItems(history[history.Count - 1]);
            // Dismissing one alert should survive undoing an unrelated task edit.
            var current = items.ToDictionary(i => i.Id);
            foreach (var restored in previous)
            {
                ReminderItem item;
                if (current.TryGetValue(restored.Id, out item) && SameInstant(restored.Due, item.Due) && restored.IsQuiet == item.IsQuiet)
                    restored.AcknowledgedFor = item.AcknowledgedFor;
            }
            Commit(previous, false);
            history.RemoveAt(history.Count - 1);
            return true;
        }

        public void SaveSettings(DeskPreferences settings)
        {
            if (settings == null) throw new ArgumentNullException("settings");
            var normalized = settings.Normalized();
            var data = Encode(normalized);
            if (settingsBytes != null && settingsBytes.SequenceEqual(data)) return;
            Write(settingsFile, settingsBytes, data);
            prefs = normalized;
            settingsBytes = data;
        }

        private void Commit(List<ReminderItem> updated, bool allowUndo)
        {
            // Persist fixed instants in UTC. The UI and its date picker use local clock time.
            var onDisk = CopyItems(updated);
            foreach (var item in onDisk) item.ConvertTimes(true);
            var data = Encode(onDisk);
            Write(taskFile, taskBytes, data);
            if (allowUndo)
            {
                history.Add(items);
                if (history.Count > 20) history.RemoveAt(0);
            }
            taskBytes = data;
            items = updated;
        }

        private static string CleanTitle(string title)
        {
            if (string.IsNullOrWhiteSpace(title)) throw new ArgumentException(T("请填写事项名称。", "Enter a task name."));
            return title.Trim();
        }
        private static List<ReminderItem> CopyItems(List<ReminderItem> list)
        {
            return list.Select(i => i.Copy()).ToList();
        }
        private static ReminderItem Find(List<ReminderItem> list, Guid id)
        {
            var found = list.FirstOrDefault(i => i.Id == id);
            if (found == null) throw new InvalidOperationException(T("这条事项已不存在。", "This task no longer exists."));
            return found;
        }

        private static DataContractJsonSerializer Serializer(Type type)
        {
            var format = new DateTimeFormat("o", CultureInfo.InvariantCulture) { DateTimeStyles = DateTimeStyles.RoundtripKind };
            return new DataContractJsonSerializer(type, new DataContractJsonSerializerSettings { DateTimeFormat = format });
        }
        private static byte[] Encode<T>(T obj)
        {
            using (var stream = new MemoryStream())
            {
                Serializer(typeof(T)).WriteObject(stream, obj);
                return stream.ToArray();
            }
        }
        private static T Decode<T>(byte[] data) where T : class
        {
            using (var stream = new MemoryStream(data, false))
            {
                var result = Serializer(typeof(T)).ReadObject(stream) as T;
                if (result == null) throw new InvalidDataException(UiLanguage.T("ReTime 数据格式无效。", "The ReTime data format is invalid."));
                return result;
            }
        }
        private static List<ReminderItem> LoadItems(byte[] bytes)
        {
            var result = bytes == null ? new List<ReminderItem>() : Decode<List<ReminderItem>>(bytes);
            var seen = new HashSet<Guid>();
            foreach (var item in result)
            {
                if (item == null || item.Id == Guid.Empty || !seen.Add(item.Id) || string.IsNullOrWhiteSpace(item.Title))
                    throw new InvalidDataException(T("ReTime 事项文件内容无效。", "The task file contains invalid data."));
                item.ConvertTimes(false);
            }
            return result;
        }
        private static DeskPreferences LoadSettings(byte[] bytes)
        {
            return bytes == null ? new DeskPreferences() : Decode<DeskPreferences>(bytes).Normalized();
        }
        private static byte[] Read(string path)
        {
            try { return File.ReadAllBytes(path); }
            catch (FileNotFoundException) { return null; }
            catch (DirectoryNotFoundException) { return null; }
        }

        private void Write(string path, byte[] expected, byte[] data)
        {
            Directory.CreateDirectory(directory);
            // Serialize the compare/write even across separate Windows login sessions.
            using (var guard = new FileStream(Path.Combine(directory, ".write-lock"), FileMode.OpenOrCreate,
                       FileAccess.ReadWrite, FileShare.None))
            {
                byte[] current = Read(path);
                bool matches = current == null ? expected == null : expected != null && current.SequenceEqual(expected);
                if (!matches)
                {
                    if (path == taskFile)
                    {
                        items = LoadItems(current);
                        taskBytes = current;
                        history.Clear();
                    }
                    else
                    {
                        prefs = LoadSettings(current);
                        settingsBytes = current;
                    }
                    throw new IOException(T("数据已在其他窗口更改，已读取最新内容。请重试。", "Another window changed the data. The latest data has been loaded. Please try again."));
                }
                string staging = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
                try
                {
                    using (var file = new FileStream(staging, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        file.Write(data, 0, data.Length);
                        file.Flush(true);
                    }
                    if (current == null) File.Move(staging, path);
                    else File.Replace(staging, path, null);
                }
                finally
                {
                    if (File.Exists(staging)) File.Delete(staging);
                }
            }
        }
    }
}
