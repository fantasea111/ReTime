using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace ReTime
{
    internal static class WindowsDesktopChecks
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr key, IntPtr detail);

        private static void Require(bool value, string reason)
        {
            if (!value) throw new InvalidOperationException(reason);
        }

        private static T ControlOf<T>(Form form, string name) where T : Control
        {
            return (T)form.Controls.Find(name, true).Single();
        }

        private static void Pump(int milliseconds)
        {
            var watch = Stopwatch.StartNew();
            do { Application.DoEvents(); Thread.Sleep(10); }
            while (watch.ElapsedMilliseconds < milliseconds);
        }

        private static void CheckBoard(string directory, string picture)
        {
            var store = new ReTimeStore(directory);
            using (var form = new MainForm(store))
            {
                form.Show();
                Pump(250);
                var brand = ControlOf<Label>(form, "brandName");
                Require(brand.Width >= brand.PreferredWidth && brand.Right <= ControlOf<Button>(form, "pendingTab").Left,
                    "Title clipped by the pending tab.");
                var input = ControlOf<TextBox>(form, "captureInput");
                var submit = ControlOf<Button>(form, "addButton");
                input.Text = "明天 09:30 开会";
                Require(submit.Enabled, "Valid quick entry must be enabled.");
                submit.PerformClick();
                var item = store.Pending.Single();
                Require(item.Title == "开会" && item.Due == DateTime.Today.AddDays(1).AddHours(9.5), "Incorrect saved reminder.");
                Require(input.Text.Length == 0, "Draft was not cleared.");
                var list = ControlOf<ListBox>(form, "reminderList");
                Require(list.Items.Count == 1, "Pending tab did not update.");
                ControlOf<Button>(form, "completedTab").PerformClick();
                Require(list.Items.Count == 0, "Completed tab contains a pending item.");
                ControlOf<Button>(form, "pendingTab").PerformClick();
                Require(list.Items.Count == 1, "Pending reminder disappeared.");
                list.SelectedIndex = 0;
                list.Focus();
                SendMessage(list.Handle, 0x0100, (IntPtr)(int)Keys.Space, IntPtr.Zero);
                SendMessage(list.Handle, 0x0101, (IntPtr)(int)Keys.Space, IntPtr.Zero);
                Require(store.Completed.Single().Id == item.Id && list.Items.Count == 0, "Space did not complete the selected reminder.");
                ControlOf<Button>(form, "undoButton").PerformClick();
                Require(store.Pending.Single().Id == item.Id && list.Items.Count == 1, "Undo did not restore the completed reminder.");
                var placement = ControlOf<Button>(form, "placementButton");
                placement.PerformClick();
                Require(!form.TopMost && placement.AccessibleName.Contains("当前置底"), "Cannot pin below.");
                placement.PerformClick();
                Require(form.TopMost && placement.AccessibleName.Contains("当前置顶"), "Cannot pin above.");
                if (picture != null)
                {
                    using (var image = new System.Drawing.Bitmap(form.Width, form.Height))
                    {
                        form.DrawToBitmap(image, form.ClientRectangle);
                        image.Save(picture, System.Drawing.Imaging.ImageFormat.Png);
                    }
                }
                int fullHeight = form.Height;
                ControlOf<Button>(form, "compactButton").PerformClick();
                Require(form.Height < fullHeight, "Compact button did not resize window.");
                int fullWidth = form.Width;
                ControlOf<Button>(form, "foldButton").PerformClick();
                Require(form.Width < fullWidth / 2, "Folded rail did not appear.");
                form.RevealBoard();
                Require(form.Width == fullWidth, "Rail did not expand back into the board.");
                var mode = ControlOf<Button>(form, "captureMode");
                var preview = ControlOf<Label>(form, "capturePreview");
                Require(mode.Text == "提醒模式", "Quick entry lost the initial reminder mode.");
                mode.PerformClick();
                input.Text = "今天 00:00 整理记录";
                Require(mode.Text == "安静模式" && preview.Text.Contains("00:00") && preview.Text.Contains("不提醒"),
                    "Silent capture must preview both the time and notification choice.");
                submit.PerformClick();
                var silent = store.Pending.Single(x=>x.Title=="整理记录");
                Require(silent.IsQuiet && silent.Due==DateTime.Today && store.Due(DateTime.Now).Count==0,
                    "Quiet note lost its time or generated an overdue alert.");
                var alert = ControlOf<Button>(form, "alertSnooze");
                Require(!alert.Visible,"Quiet note opened an alert bar.");
                store.Add("到点事项", DateTime.Now.AddMinutes(-1),false);
                for (int i = 0; i < 40 && !alert.Visible; i++) Pump(100);
                Require(alert.Visible, "Due alert did not appear.");
                alert.PerformClick();
                Require(store.Pending.Single(x => x.Title == "到点事项").Due > DateTime.Now.AddMinutes(9), "Snooze failed.");
                input.Text = "未写完的草稿";
                form.Close();
            }
            var reopened = new ReTimeStore(directory);
            Require(reopened.Pending.Count == 3 && reopened.Settings.QuietByDefault && reopened.Settings.Compact && !reopened.Settings.Folded &&
                reopened.Settings.Placement == "top" && reopened.Settings.Draft == "未写完的草稿",
                "Window settings, draft or reminders lost after reopen.");
            Console.WriteLine("PASS real WinForms board: capture, tabs, layering, compact, rail, due alert, snooze and reopen");
        }

        private static void CheckEditor()
        {
            var expected=DateTime.Today.AddDays(1).AddHours(15);
            using(var editor=new EditReminderDialog("",null,true,true))
            {
                editor.Show();
                var name=ControlOf<TextBox>(editor,"reminderTitle");
                name.Text="明天下午三点开会";
                Require(editor.IsQuiet && editor.ReminderTitle=="开会" && editor.DueTime==expected,
                    "An expression typed directly into the calendar did not fill the date and time.");
                ControlOf<DateTimePicker>(editor,"reminderTime").Value=expected.AddHours(1);
                name.Text="后天下午两点复盘";
                Require(editor.DueTime==expected.AddHours(1),"Typing overwrote a manually selected time.");
                ControlOf<CheckBox>(editor,"scheduled").Checked=false;
                name.Text="后天下午两点提交";
                Require(!editor.DueTime.HasValue,"Typing overrode the explicit untimed choice.");
            }
            using(var editor=new EditReminderDialog("开会",expected,false,false))
            {
                editor.Show();
                ControlOf<TextBox>(editor,"reminderTitle").Text="明天九点结束";
                ControlOf<ComboBox>(editor,"itemMode").SelectedIndex=1;
                Require(editor.IsQuiet && editor.DueTime==expected && editor.ReminderTitle=="明天九点结束",
                    "Changing an existing title or mode unexpectedly replaced its saved schedule.");
            }
            Console.WriteLine("PASS calendar: extracted time, quiet mode, manual override and existing item editing");
        }

        [STAThread]
        public static int Main(string[] args)
        {
            if (WindowsModelChecks.Main() != 0) return 1;
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            var fixture = Path.Combine(Path.GetTempPath(), "ReTime-gui-" + Guid.NewGuid().ToString("N"));
            try { CheckBoard(fixture, args.Length == 1 ? args[0] : null); CheckEditor(); return 0; }
            catch (Exception ex) { Console.Error.WriteLine(ex); return 1; }
            finally { if (Directory.Exists(fixture)) Directory.Delete(fixture, true); }
        }
    }
}
