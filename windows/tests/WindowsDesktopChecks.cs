using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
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

        private static void CheckBoard(string directory)
        {
            var store = new ReTimeStore(directory);
            var prefs=store.Settings;
            prefs.Language=UiLanguage.Chinese;
            store.SaveSettings(prefs);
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

        private static void CheckNextTask(string directory)
        {
            var store = new ReTimeStore(directory);
            var date = DateTime.Today.AddDays(1);
            store.Add("R&D – review & approve", DateTime.Now.AddMinutes(-1), false);
            for (int i = 0; i < 12; i++)
            {
                store.Add("Task " + i, date.AddMinutes(i), true);
                store.Add("Completed " + i, null, true);
                store.Toggle(store.Pending.Single(item => item.Title == "Completed " + i).Id);
            }
            using (var board = new MainForm(store))
            {
                board.Show();
                Pump(100);
                var finish = ControlOf<Button>(board, "alertComplete");
                var alertTitle = ControlOf<Label>(board, "alertTitle");
                Require(finish.Visible && !alertTitle.UseMnemonic && alertTitle.Text.Contains("R&D"),
                    "The inline alert did not show the original task title and a visible completion action.");
                finish.PerformClick();
                Require(store.Due(DateTime.Now).Count == 0 && !finish.Visible &&
                    store.Completed.Any(item => item.Title == "R&D – review & approve"),
                    "The inline action did not complete the due task.");

                var list = ControlOf<ListBox>(board, "reminderList");
                list.TopIndex = 7;
                ControlOf<Button>(board, "completedTab").PerformClick();
                Require(list.TopIndex == 0, "Done inherited the scroll offset of To do.");
                ControlOf<Button>(board, "pendingTab").PerformClick();
                list.Focus();
                list.SelectedIndex = 0;
                var next = ((ReminderItem)list.Items[1]).Id;
                SendMessage(list.Handle, 0x0100, (IntPtr)(int)Keys.Space, IntPtr.Zero);
                SendMessage(list.Handle, 0x0101, (IntPtr)(int)Keys.Space, IntPtr.Zero);
                Require(list.Focused && list.SelectedIndex == 0 && ((ReminderItem)list.SelectedItem).Id == next,
                    "Completing a task lost keyboard selection instead of moving to the next task.");
            }
        }

        private enum SettingsExit { Save, Escape, Close }

        private static void SelectLanguage(Form board, string language, SettingsExit exit)
        {
            bool english=language==UiLanguage.English;
            Exception failure=null;
            board.BeginInvoke(new Action(()=>
            {
                var dialog=Application.OpenForms.OfType<DeskSettingsDialog>().Single();
                try
                {
                    ControlOf<RadioButton>(dialog,english ? "languageChoice1" : "languageChoice0").PerformClick();
                    Require(dialog.Text==(english ? "Desktop settings" : "桌面设置") &&
                        ((Button)dialog.AcceptButton).Text==(english ? "Save" : "保存") &&
                        ControlOf<SegmentedChoice>(dialog,"sideChoice").SelectedText==(english ? "Right edge" : "屏幕右侧"),
                        "The visible settings dialog did not change language in place.");
                    Require(ControlOf<Button>(board,"captureMode").Text==(english ? "Quiet" : "安静模式"),
                        "The visible board did not change while settings were open.");
                    if (exit == SettingsExit.Save) dialog.AcceptButton.PerformClick();
                    else
                    {
                        ControlOf<TrackBar>(dialog,"opacityChoice").Value = 60;
                        Require(Math.Abs(board.Opacity - .60) < .01, "Opacity did not preview on the board.");
                        if (exit == SettingsExit.Escape)
                        {
                            var key = Message.Create(dialog.Handle, 0x0100, (IntPtr)(int)Keys.Escape, IntPtr.Zero);
                            Require(dialog.PreProcessMessage(ref key), "Settings did not handle Escape.");
                        }
                        else ControlOf<Button>(dialog,"closeSettings").PerformClick();
                    }
                    Require(dialog.DialogResult == (exit == SettingsExit.Save ? DialogResult.OK : DialogResult.Cancel),
                        "Unexpected result when dismissing settings with " + exit);
                }
                catch(Exception ex) { failure=ex; }
                finally { if (failure != null) dialog.CancelButton.PerformClick(); }
            }));
            ControlOf<Button>(board,"settingsButton").PerformClick();
            if(failure!=null) throw failure;
        }

        private static void CheckLanguage(string directory)
        {
            var store=new ReTimeStore(directory);
            var prefs=store.Settings;
            prefs.Language=UiLanguage.Chinese;
            prefs.QuietByDefault=true;
            prefs.Draft="明天下午三点开会";
            store.SaveSettings(prefs);
            store.Add("中文 Title",DateTime.Now.AddMinutes(-1),false);
            var previous=store.Pending.Single();

            using(var board=new MainForm(store))
            {
                board.Show(); Pump(100);
                var input=ControlOf<TextBox>(board,"captureInput");
                var preview=ControlOf<Label>(board,"capturePreview");
                var submit=ControlOf<Button>(board,"addButton");
                Require(preview.Text.Contains("明天") && submit.Enabled, "Missing initial Chinese preview.");
                foreach (var exit in new[] { SettingsExit.Escape, SettingsExit.Close })
                {
                    SelectLanguage(board,UiLanguage.English,exit);
                    Require(board.Text.Contains("桌面提醒") && store.Settings.Language==UiLanguage.Chinese &&
                        store.Settings.Opacity==prefs.Opacity && Math.Abs(board.Opacity-prefs.Opacity/100.0)<.01 &&
                        preview.Text.Contains("明天"),
                        exit + " did not restore the previous language and opacity.");
                }
                SelectLanguage(board,UiLanguage.English,SettingsExit.Save);
                Require(board.Text.Contains("Desktop reminders") && input.AccessibleName=="Task and time" &&
                    ControlOf<ListBox>(board,"reminderList").AccessibleName=="Reminder list" &&
                    ControlOf<Button>(board,"pendingTab").Text.StartsWith("To do") &&
                    ControlOf<Button>(board,"alertSnooze").Text=="Snooze 10m" &&
                    preview.Text=="Tomorrow 15:00 · No alert", "English capture preview or controls did not update.");
                var tray=(NotifyIcon)typeof(MainForm).GetField("tray",
                    System.Reflection.BindingFlags.Instance|System.Reflection.BindingFlags.NonPublic).GetValue(board);
                Require(tray.Text.Contains("1 due") && tray.ContextMenuStrip.Items[0].Text=="Show reminders" &&
                    tray.ContextMenuStrip.Items[5].Text=="Quit ReTime", "The notification area still uses the previous language.");
                Require(input.Text==prefs.Draft && store.Pending.Single().Id==previous.Id &&
                    store.Due(DateTime.Now).Single().Due==previous.Due,"Changing language altered draft, reminders or due status.");
                input.Text="12月4日 开会";
                Require(!submit.Enabled && preview.Text.Contains("Add a time"), "English parser error was not shown.");
                input.Text="Meeting tomorrow at 3 pm";
                Require(submit.Enabled && preview.Text=="Tomorrow 15:00 · No alert", "English time expression not previewed.");
                SelectLanguage(board,UiLanguage.Chinese,SettingsExit.Save);
                Require(submit.Enabled && preview.Text.Contains("明天 15:00") && input.Text=="Meeting tomorrow at 3 pm",
                    "Chinese display did not preserve English input and its schedule.");
                SelectLanguage(board,UiLanguage.English,SettingsExit.Save);
                board.FoldBoard(); Pump(100);
                var card=Application.OpenForms.OfType<DueWindow>().Single(f=>f.Visible);
                Require(card.ReminderId==previous.Id && ControlOf<Label>(card,"dueTitle").Text=="中文 Title" &&
                    ControlOf<Button>(card,"dueComplete").Text=="Done","The real reminder card is not localized.");
                board.RevealBoard();
                board.Close();
            }
            var reopened=new ReTimeStore(directory);
            Require(reopened.Settings.Language==UiLanguage.English && reopened.Settings.Draft=="Meeting tomorrow at 3 pm" &&
                reopened.Settings.QuietByDefault && reopened.Due(DateTime.Now).Single().Id==previous.Id,
                "Saved language, draft, capture mode or alert did not survive restart.");
            using(var board=new MainForm(reopened))
            {
                Require(ControlOf<Button>(board,"settingsButton").AccessibleName=="Desktop settings",
                    "Freshly constructed board did not apply the saved language.");
            }
            Console.WriteLine("PASS real language switch, cancellation, cross-language previews, due card, restart");
        }

        private static void CheckEditorRepaint(Control control)
        {
            const int printClient = 0x0318, clientArea = 0x0004;
            var stale = Color.Magenta;
            using (var pixels = new Bitmap(control.Width, control.Height, PixelFormat.Format32bppRgb))
            {
                // Paint into known old pixels through the live control's window procedure.
                using (var g = Graphics.FromImage(pixels))
                {
                    g.Clear(stale);
                    var dc = g.GetHdc();
                    try { SendMessage(control.Handle, printClient, dc, (IntPtr)clientArea); }
                    finally { g.ReleaseHdc(dc); }
                }
                for (int y = 0; y < pixels.Height; y++)
                    for (int x = 0; x < pixels.Width; x++)
                        if (pixels.GetPixel(x, y).ToArgb() == stale.ToArgb())
                            throw new InvalidOperationException(control.Name + " left an old pixel at " + x + "," + y);

                if (control is DialogSwitch)
                {
                    // The space between the label and thumb, including the lower strip, is plain paper.
                    for (int y = 2; y < pixels.Height - 2; y++)
                        for (int x = pixels.Width / 2; x < pixels.Width * 3 / 4; x++)
                            if (pixels.GetPixel(x, y).ToArgb() != control.BackColor.ToArgb())
                                throw new InvalidOperationException("Unexpected ink between the time label and switch.");
                }
            }
        }

        private static void CheckEditor(string boardPreview)
        {
            var expected=DateTime.Today.AddDays(1).AddHours(15);
            using(var editor=new EditReminderDialog("",null,true,true))
            {
                editor.Show();
                var name=ControlOf<TextBox>(editor,"reminderTitle");
                Require(editor.Text=="Add task" && name.AccessibleName=="Task name" &&
                    ControlOf<DateTimePicker>(editor,"reminderDate").CustomFormat.StartsWith("MM"),
                    "The English calendar or input label did not update.");
                var save = (Button)editor.AcceptButton;
                Require(!save.Enabled && ControlOf<Label>(editor, "editorTitle").Text == editor.Text &&
                    ControlOf<Button>(editor, "closeEditor").AccessibleName == "Close editor",
                    "The empty editor did not expose its title, close action and disabled save.");
                name.Text="明天开会";
                Require(save.Enabled && editor.ReminderTitle == "明天开会",
                    "A relative day in an ordinary title should keep its existing literal wording.");
                name.Text="明天 9: 开会";
                var incomplete = Agenda.Parse(name.Text, DateTime.Now);
                Require(incomplete.Error != null && !save.Enabled &&
                    ControlOf<Label>(editor, "timingHint").Text == UiLanguage.ParseError(incomplete.Error),
                    "An incomplete clock could silently save as an untimed task.");
                name.Text="明天下午三点开会";
                Require(editor.IsQuiet && editor.ReminderTitle=="开会" && editor.DueTime==expected,
                    "An expression typed directly into the calendar did not fill the date and time.");
                ControlOf<DateTimePicker>(editor,"reminderTime").Value=expected.AddHours(1);
                Require(save.Enabled && name.Text=="开会", "The inferred time remained in the title after manual scheduling.");
                name.AppendText("，带上报告");
                Require(editor.ReminderTitle=="开会，带上报告", "Continuing a manually timed task restored the old time in its title.");
                name.Text="后天下午两点复盘";
                Require(editor.DueTime==expected.AddHours(1),"Typing overwrote a manually selected time.");
                ControlOf<CheckBox>(editor,"scheduled").Checked=false;
                name.Text="后天下午两点提交";
                Require(!editor.DueTime.HasValue,"Typing overrode the explicit untimed choice.");
            }
            UiLanguage.Use(UiLanguage.Chinese);
            using(var editor=new EditReminderDialog("整理项目纪要",expected,false,false))
            {
                editor.Show();
                Pump(80);
                var schedule = ControlOf<CheckBox>(editor,"scheduled");
                var day = ControlOf<DateTimePicker>(editor,"reminderDate");
                var time = ControlOf<DateTimePicker>(editor,"reminderTime");
                var remind = ControlOf<RadioButton>(editor,"itemMode0");
                var quiet = ControlOf<RadioButton>(editor,"itemMode1");
                CheckEditorRepaint(schedule);
                CheckEditorRepaint(remind);
                CheckEditorRepaint(quiet);
                CheckEditorRepaint((Button)editor.AcceptButton);
                CheckEditorRepaint((Button)editor.CancelButton);
                SavePreview(editor, boardPreview == null ? null : Path.Combine(Path.GetDirectoryName(boardPreview), "edit-zh.png"));
                ControlOf<TextBox>(editor,"reminderTitle").Text="明天九点结束";
                quiet.PerformClick();
                schedule.Checked = false;
                editor.Refresh();
                CheckEditorRepaint(schedule);
                Require(!day.Enabled && !time.Enabled && !editor.DueTime.HasValue,
                    "An unscheduled item still has an active date or time.");
                schedule.Checked = true;
                editor.Refresh();
                CheckEditorRepaint(schedule);
                CheckEditorRepaint(remind);
                CheckEditorRepaint(quiet);
                Require(day.Enabled && time.Enabled, "Restoring the schedule did not enable both date controls.");
                Require(editor.IsQuiet && editor.DueTime==expected && editor.ReminderTitle=="明天九点结束",
                    "Changing an existing title or mode unexpectedly replaced its saved schedule.");
            }
            Console.WriteLine("PASS calendar: extracted time, quiet mode, manual override and existing item editing");
        }

        private static void SavePreview(Form form, string path)
        {
            form.PerformLayout();
            form.Refresh();
            Pump(80);
            var bounds = form.ClientRectangle;
            Require(form.FormBorderStyle == FormBorderStyle.None && bounds.Size == form.Size,
                "The preview needs the actual borderless window surface.");
            var corners = new[] { bounds.Location, new Point(bounds.Right - 1, 0),
                new Point(0, bounds.Bottom - 1), new Point(bounds.Right - 1, bounds.Bottom - 1) };
            var center = new Point(bounds.Width / 2, bounds.Height / 2);
            Require(form.Region != null && corners.All(p => !form.Region.IsVisible(p)) &&
                form.Region.IsVisible(center), "The live window has square or missing corners.");

            // DrawToBitmap prints the controls, but does not copy the HWND's shape into the alpha channel.
            using (var native = new Bitmap(bounds.Width, bounds.Height, PixelFormat.Format32bppRgb))
            using (var image = new Bitmap(bounds.Width, bounds.Height, PixelFormat.Format32bppArgb))
            using (var outline = WindowSurface.OutlineFor(form))
            {
                form.DrawToBitmap(native, bounds);
                using (var g = Graphics.FromImage(image))
                using (var content = new TextureBrush(native, WrapMode.Clamp))
                {
                    g.Clear(Color.Transparent);
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    g.FillPath(content, outline);
                }
                Require(corners.All(p => image.GetPixel(p.X, p.Y).A == 0) &&
                    image.GetPixel(center.X, center.Y).A == 255, "The PNG lost the window's transparent corners.");
                int radius = (int)Math.Ceiling(WindowSurface.RadiusFor(form));
                bool smooth = false;
                for (int y = 0; y < radius && !smooth; y++)
                    for (int x = 0; x < radius && !smooth; x++)
                    {
                        byte alpha = image.GetPixel(x, y).A;
                        smooth = alpha > 0 && alpha < 255;
                    }
                Require(smooth, "The exported corner is aliased.");
                if (path != null) image.Save(path, ImageFormat.Png);
            }
        }

        private static void CheckAppearance(string directory, string picture)
        {
            var store = new ReTimeStore(directory);
            var nextDay = DateTime.Today.AddDays(1);
            store.Add("项目例会", nextDay.AddHours(9.5), false);
            store.Add("整理会议纪要", nextDay.AddHours(15), true);
            store.Add("确认下次讨论的议题", null, true);
            var prefs = store.Settings;
            prefs.Language = UiLanguage.Chinese;
            store.SaveSettings(prefs);
            using (var board = new MainForm(store))
            {
                board.Show();
                Pump(100);
                var input = ControlOf<TextBox>(board,"captureInput");
                Require(input.Font.SizeInPoints >= 11 && Paper.Row.SizeInPoints >= 11 &&
                    Paper.Small.SizeInPoints >= 9.5f, "Windows capture, task or secondary text is too small.");
                var mode = ControlOf<Button>(board,"captureMode");
                Require(input.Right <= mode.Left && mode.Right <= ControlOf<Button>(board,"addButton").Left,
                    "The capture input overlaps its mode or submit button.");
                var list = ControlOf<ListBox>(board, "reminderList");
                Require(list.ItemHeight >= Math.Ceiling(68 * board.DeviceDpi / 96.0),
                    "The list rows do not have space for the larger font.");
                SavePreview(board, picture);
                foreach (var language in new[] { UiLanguage.Chinese, UiLanguage.English })
                {
                    prefs.Language = language;
                    UiLanguage.Use(language);
                    using (var settings = new DeskSettingsDialog(prefs))
                    {
                        settings.Show(board);
                        Pump(80);
                        var heading = ControlOf<Label>(settings, "settingsTitle");
                        var close = ControlOf<Button>(settings, "closeSettings");
                        Require(settings.FormBorderStyle == FormBorderStyle.None && heading.Text == settings.Text &&
                            close.AccessibleName == (language == UiLanguage.English ? "Close settings" : "关闭设置") &&
                            heading.Right <= close.Left, "The settings title and close button did not fit the custom header.");
                        var choices = new[] { "languageChoice", "placementChoice", "sideChoice" };
                        foreach (string group in choices)
                        {
                            var buttons = ControlOf<SegmentedChoice>(settings, group).Controls.OfType<RadioButton>().ToArray();
                            Require(buttons.Length >= 2 && buttons.Count(b => b.Checked) == 1, "Missing selection in " + group);
                            foreach (var button in buttons)
                            {
                                var label = TextRenderer.MeasureText(button.Text, button.Font, Size.Empty,
                                    TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
                                Require(button.Visible && button.Width >= label.Width && button.Height >= label.Height,
                                    "Clipped setting option: " + button.Text);
                            }
                        }
                        Require(Math.Abs(WindowSurface.RadiusFor(board) / (double)board.DeviceDpi -
                            WindowSurface.RadiusFor(settings) / (double)settings.DeviceDpi) < 0.01,
                            "Settings and board have different corner radii at the same scale.");
                        string name = language == UiLanguage.English ? "settings-en.png" : "settings-zh.png";
                        SavePreview(settings, picture == null ? null : Path.Combine(Path.GetDirectoryName(picture), name));
                        var middle = ControlOf<RadioButton>(settings, "placementChoice1");
                        middle.PerformClick();
                        ControlOf<RadioButton>(settings, "sideChoice0").PerformClick();
                        var opacity = ControlOf<TrackBar>(settings, "opacityChoice");
                        opacity.Value = 71;
                        opacity.Focus();
                        SendMessage(opacity.Handle, 0x0100, (IntPtr)(int)Keys.Right, IntPtr.Zero);
                        SendMessage(opacity.Handle, 0x0101, (IntPtr)(int)Keys.Right, IntPtr.Zero);
                        var changed = store.Settings;
                        settings.ApplyTo(changed);
                        Require(changed.Placement == "normal" && changed.Side == "left" && changed.Opacity == 72,
                            "Settings selections did not apply.");
                    }
                }
            }
            Console.WriteLine("PASS Windows typography, bilingual settings layout and controls");
        }

        [STAThread]
        public static int Main(string[] args)
        {
            if (WindowsModelChecks.Main() != 0) return 1;
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            var fixture = Path.Combine(Path.GetTempPath(), "ReTime-gui-" + Guid.NewGuid().ToString("N"));
            try
            {
                CheckBoard(fixture);
                CheckNextTask(Path.Combine(fixture, "next-task"));
                CheckLanguage(Path.Combine(fixture,"languages"));
                CheckEditor(args.Length == 1 ? args[0] : null);
                CheckAppearance(Path.Combine(fixture,"appearance"), args.Length == 1 ? args[0] : null);
                return 0;
            }
            catch (Exception ex) { Console.Error.WriteLine(ex); return 1; }
            finally { if (Directory.Exists(fixture)) Directory.Delete(fixture, true); }
        }
    }
}
