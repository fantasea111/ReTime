using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using static ReTime.UiLanguage;

namespace ReTime
{
    internal abstract class DeskDialog : Form
    {
        protected const int DialogWidth = 440;
        protected const int Inset = 22;
        protected const int ContentWidth = DialogWidth - Inset * 2;
        private readonly Panel body;
        protected readonly Label Heading;
        protected readonly MarkButton CloseButton;

        protected DeskDialog(string caption, int contentHeight, string headingName, string closeName, string closeLabel)
        {
            SuspendLayout();
            Text = caption;
            Font = Paper.Body;
            ForeColor = Paper.Ink;
            BackColor = Paper.Surface;
            AutoScaleDimensions = new SizeF(96, 96);
            AutoScaleMode = AutoScaleMode.Dpi;
            FormBorderStyle = FormBorderStyle.None;
            ClientSize = new Size(DialogWidth, contentHeight + 58 + 67);
            StartPosition = FormStartPosition.CenterParent;
            MaximizeBox = false;
            MinimizeBox = false;
            ShowInTaskbar = false;
            ShowIcon = false;

            var container = new Panel { BackColor = Paper.Surface };
            Controls.Add(container);
            WindowSurface.Apply(this, container);
            ClientSizeChanged += (sender, args) => WindowSurface.Apply(this, container);
            DpiChanged += (sender, args) => WindowSurface.Apply(this, container);
            // Keep actions reachable on short or high-DPI desktops.
            body = new Panel { Dock = DockStyle.Fill, AutoScroll = true, TabIndex = 0 };
            container.Controls.Add(body);
            var footer = new Panel { Dock = DockStyle.Bottom, Size = new Size(DialogWidth, 67), TabIndex = 1 };
            container.Controls.Add(footer);
            footer.Controls.Add(new Panel { Bounds = new Rectangle(Inset, 0, ContentWidth, 1), BackColor = Paper.Line,
                Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right });
            var save = new DialogAction(true) {
                Name = "saveButton", Text = T("保存", "Save"), DialogResult = DialogResult.OK,
                Bounds = new Rectangle(DialogWidth - Inset - 94, 15, 94, 37), TabIndex = 1
            };
            var cancel = new DialogAction(false) {
                Name = "cancelButton", Text = T("取消", "Cancel"), DialogResult = DialogResult.Cancel,
                Bounds = new Rectangle(DialogWidth - Inset - 192, 15, 88, 37), TabIndex = 0
            };
            footer.Controls.AddRange(new Control[] { cancel, save });
            // Anchor after parenting: the original right margin must be measured against the footer.
            save.Anchor = cancel.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            AcceptButton = save;
            CancelButton = cancel;

            var header = new Panel { Size = new Size(container.ClientSize.Width, 58), Dock = DockStyle.Top, TabIndex = 2 };
            container.Controls.Add(header);
            Heading = new Label { Name = headingName, Text = caption, AutoSize = false, Font = Paper.RowEmphasis,
                Bounds = new Rectangle(Inset, 0, 295, 58), TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false };
            header.Controls.Add(Heading);
            CloseButton = new MarkButton(closeName, closeLabel, Mark.Close, (sender, args) =>
            {
                DialogResult = DialogResult.Cancel;
                Close();
            }) { Bounds = new Rectangle(header.Width - Inset - 30, 13, 32, 32),
                 Anchor = AnchorStyles.Right | AnchorStyles.Top };
            header.Controls.Add(CloseButton);
            var headerLine = new Panel { Bounds = new Rectangle(Inset, 57, header.Width - Inset * 2, 1),
                Anchor = AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom, BackColor = Paper.Line };
            header.Controls.Add(headerLine);
            header.MouseDown += DragHeader;
            Heading.MouseDown += DragHeader;
        }

        [DllImport("user32.dll")]
        private static extern bool ReleaseCapture();
        [DllImport("user32.dll")]
        private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr wParam, IntPtr lParam);

        private void DragHeader(object sender, MouseEventArgs args)
        {
            if (args.Button != MouseButtons.Left) return;
            var cursor = Cursor.Position;
            ReleaseCapture();
            // Give the borderless window native caption dragging across monitors.
            const int nonClientButtonDown = 0x00A1, caption = 2;
            SendMessage(Handle, nonClientButtonDown, (IntPtr)caption, (IntPtr)((cursor.Y << 16) | (cursor.X & 0xffff)));
        }

        protected T Place<T>(T control, int x, int y, int width, int height) where T : Control
        {
            control.SetBounds(x, y, width, height);
            body.Controls.Add(control);
            return control;
        }

        protected Label Caption(string text, int x, int y, int width, int height)
        {
            return Place(new Label { Text = text, TextAlign = ContentAlignment.MiddleLeft,
                UseMnemonic = false }, x, y, width, height);
        }

        protected void Divider(int y)
        {
            Place(new Panel { BackColor = Paper.Line }, Inset, y, ContentWidth, 1);
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            var monitor = Owner == null ? Screen.FromControl(this) : Screen.FromControl(Owner);
            var work = monitor.WorkingArea;
            Size = new Size(Math.Min(Width, work.Width), Math.Min(Height, work.Height));
        }
    }

    internal sealed class EditReminderDialog : DeskDialog
    {
        private readonly TextBox name;
        private readonly CheckBox scheduled;
        private readonly DateTimePicker day, time;
        private readonly SegmentedChoice mode;
        private readonly Label timingHint;
        private bool manuallyScheduled, fillingSchedule;
        private string detectedTitle, timingIssue;
        private DateTime? selectedInstant;
        internal string ReminderTitle { get { return detectedTitle ?? name.Text.Trim(); } }
        internal bool IsQuiet { get { return mode.SelectedIndex == 1; } }
        internal DateTime? DueTime
        {
            get
            {
                if (!scheduled.Checked) return null;
                return selectedInstant ?? day.Value.Date.AddHours(time.Value.Hour).AddMinutes(time.Value.Minute);
            }
        }

        internal EditReminderDialog(string title, DateTime? due, bool isNew, bool isQuiet)
            : base(isNew ? T("添加事项", "Add task") : T("编辑事项", "Edit task"), 320,
                "editorTitle", "closeEditor", T("关闭编辑", "Close editor"))
        {
            string titleLabel = T("事项名称", "Task name");
            Caption(titleLabel, Inset, 15, ContentWidth, 26);
            var field = Place(new Panel { BackColor = Color.White }, Inset, 48, ContentWidth, 42);
            name = new TextBox { Name = "reminderTitle", AccessibleName = titleLabel, Text = title ?? "",
                BorderStyle = BorderStyle.None, MaxLength = 32767, BackColor = Color.White, ForeColor = Paper.Ink };
            field.Controls.Add(name);
            field.Layout += (sender, args) =>
            {
                int padding = (int)Math.Round(10 * field.DeviceDpi / 96.0);
                name.SetBounds(padding, Math.Max(0, (field.ClientSize.Height - name.PreferredHeight) / 2),
                    Math.Max(1, field.ClientSize.Width - padding * 2), name.PreferredHeight);
            };
            field.Paint += (sender, args) => ControlPaint.DrawBorder(args.Graphics, field.ClientRectangle,
                name.Focused ? Paper.Ink : Paper.Line, ButtonBorderStyle.Solid);
            field.Click += (sender, args) => name.Focus();
            name.GotFocus += (sender, args) => field.Invalidate();
            name.LostFocus += (sender, args) => field.Invalidate();
            field.PerformLayout();

            string modeLabel = T("记事模式", "Task mode");
            Caption(modeLabel, Inset, 109, 122, 40);
            mode = Place(new SegmentedChoice("itemMode", 2) { AccessibleName = modeLabel },
                158, 109, DialogWidth - Inset - 158, 40);
            mode.SetLabels(T("提醒模式", "Remind"), T("安静模式", "Quiet"));
            mode.SelectedIndex = isQuiet ? 1 : 0;
            Divider(167);
            scheduled = Place(new DialogSwitch { Name = "scheduled", Text = T("设置时间", "Set a time"),
                Checked = due.HasValue || isNew }, Inset, 180, ContentWidth, 35);

            selectedInstant = due;
            var initial = due ?? DateTime.Now.Date.AddMinutes(Math.Ceiling((DateTime.Now.TimeOfDay.TotalMinutes+1)/30)*30);
            day = Place(new DateTimePicker { Name = "reminderDate", AccessibleName = T("事项日期", "Task date"),
                Format = DateTimePickerFormat.Custom, CustomFormat = T("yyyy'-'MM'-'dd", "MM'/'dd'/'yyyy") },
                Inset, 231, 239, 34);
            time = Place(new DateTimePicker { Name = "reminderTime", AccessibleName = T("事项时刻", "Task time"),
                Format = DateTimePickerFormat.Custom, CustomFormat = "HH':'mm", ShowUpDown = true },
                273, 231, DialogWidth - Inset - 273, 34);
            timingHint = Caption("", Inset, 270, ContentWidth, 42);
            timingHint.Name = "timingHint";
            timingHint.Font = Paper.Small;
            timingHint.ForeColor = Paper.Muted;
            if (initial >= day.MinDate && initial <= day.MaxDate) { day.Value = initial; time.Value = initial; }
            scheduled.CheckedChanged += (sender, args) => TrackManualSchedule();
            mode.SelectionChanged += (sender, args) => RefreshTiming();
            day.ValueChanged += (sender, args) => TrackManualSchedule();
            time.ValueChanged += (sender, args) => TrackManualSchedule();
            RefreshTiming();

            name.TextChanged += (sender, args) =>
            {
                if (isNew && !manuallyScheduled) DetectSchedule(initial);
                else RefreshTiming();
            };
            if (isNew && !due.HasValue && name.TextLength > 0) DetectSchedule(initial);
            Shown += (sender, args) => { name.Focus(); name.SelectionStart = name.TextLength; };
            ResumeLayout(true);
        }

        private void RefreshTiming()
        {
            day.Enabled = time.Enabled = scheduled.Checked;
            ((Button)AcceptButton).Enabled = ReminderTitle.Length > 0 && timingIssue == null;
            timingHint.Text = timingIssue != null ? UiLanguage.ParseError(timingIssue) :
                !scheduled.Checked ? T("仅记录，不设提醒", "No time set") : IsQuiet ? T("保留事项时间，到点不提醒", "Keep the time without sending a reminder.") :
                T("在所选时间提醒", "Notify at the selected time.");
        }

        private void TrackManualSchedule()
        {
            if(fillingSchedule) return;
            manuallyScheduled=true;
            if(detectedTitle!=null)
            {
                // The chosen picker time replaces the expression; further typing edits only the task.
                string title=detectedTitle;
                detectedTitle=null;
                name.Text=title;
                name.SelectionStart=name.TextLength;
            }
            selectedInstant=null;
            timingIssue=null;
            RefreshTiming();
        }
        private void DetectSchedule(DateTime initial)
        {
            if(manuallyScheduled) return;
            var parsed=Agenda.Parse(name.Text,DateTime.Now);
            bool wasDetected=detectedTitle!=null;
            bool inRange=parsed.Due.HasValue && parsed.Due.Value>=day.MinDate && parsed.Due.Value<=day.MaxDate;
            timingIssue=parsed.Error ?? (parsed.Due.HasValue && !inRange ? "日期超出了支持范围，请另选日期" : null);
            detectedTitle=inRange && parsed.Error==null ? parsed.Title : null;
            fillingSchedule=true;
            try
            {
                if(detectedTitle!=null)
                {
                    selectedInstant=parsed.Due;
                    scheduled.Checked=true;
                    day.Value=parsed.Due.Value; time.Value=parsed.Due.Value;
                }
                else if(parsed.Error!=null || parsed.Due.HasValue || wasDetected)
                {
                    selectedInstant=null;
                    // An unresolved expression can be corrected directly with the date pickers.
                    scheduled.Checked=timingIssue!=null;
                    if(initial>=day.MinDate && initial<=day.MaxDate) { day.Value=initial; time.Value=initial; }
                }
            }
            finally { fillingSchedule=false; RefreshTiming(); }
        }
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (DialogResult==DialogResult.OK)
            {
                if (ReminderTitle.Length==0 || timingIssue!=null) { e.Cancel=true; name.Focus(); }
                else if (DueTime.HasValue && TimeZoneInfo.Local.IsInvalidTime(DueTime.Value))
                { e.Cancel=true; MessageBox.Show(this,T("本地时钟会跳过这个时刻，请选择其他时间。", "The clock skips this local time. Choose another time."),T("提醒时间", "Reminder time"),MessageBoxButtons.OK,MessageBoxIcon.Information); }
            }
            base.OnFormClosing(e);
        }
    }

    internal sealed class DeskSettingsDialog : DeskDialog
    {
        private readonly SegmentedChoice language, placement, side;
        private readonly DialogSwitch compact;
        private readonly TrackBar opacity;
        private readonly Label layer, edge, opacityLabel, percent;
        internal event Action<string> LanguageChanged;
        internal event Action<int> OpacityPreview;
        private string SelectedLanguage { get { return language.SelectedIndex == 1 ? English : Chinese; } }

        internal DeskSettingsDialog(DeskPreferences preferences) : base("", 300, "settingsTitle", "closeSettings", "")
        {
            const int valueLeft = 158, valueWidth = DialogWidth - Inset - valueLeft;
            Caption("语言 / Language", Inset, 12, 129, 40);
            language = Place(new SegmentedChoice("languageChoice", 2) { AccessibleName = "语言 / Language" },
                valueLeft, 12, valueWidth, 40);
            language.SetLabels("简体中文", "English");
            language.SelectedIndex = preferences.Language == English ? 1 : 0;
            Divider(65);

            layer = Caption("", Inset, 80, 129, 40);
            placement = Place(new SegmentedChoice("placementChoice", 3), valueLeft, 80, valueWidth, 40);
            placement.SelectedIndex = preferences.Placement == "top" ? 0 : preferences.Placement == "bottom" ? 2 : 1;
            edge = Caption("", Inset, 131, 129, 40);
            side = Place(new SegmentedChoice("sideChoice", 2), valueLeft, 131, valueWidth, 40);
            side.SelectedIndex = preferences.Side == "left" ? 0 : 1;
            compact = Place(new DialogSwitch { Name = "compactChoice", Checked = preferences.Compact },
                Inset, 181, ContentWidth, 34);
            Divider(228);

            opacityLabel = Caption("", Inset, 239, ContentWidth - 72, 27);
            percent = Caption("", DialogWidth - Inset - 64, 239, 64, 27);
            percent.TextAlign = ContentAlignment.MiddleRight;
            percent.ForeColor = Paper.Muted;
            opacity = Place(new OpacitySlider { Name = "opacityChoice", Minimum = 50, Maximum = 100,
                Value = Math.Max(50, Math.Min(100, preferences.Opacity)), AutoSize = false,
                TickStyle = TickStyle.None, SmallChange = 1, LargeChange = 5, BackColor = Paper.Surface },
                Inset, 266, ContentWidth, 28);
            opacity.ValueChanged += (sender, args) =>
            {
                percent.Text = opacity.Value + "%";
                OpacityPreview?.Invoke(opacity.Value);
            };
            percent.Text = opacity.Value + "%";
            RefreshLabels();
            language.SelectionChanged += (sender, args) =>
            {
                UiLanguage.Use(SelectedLanguage);
                RefreshLabels();
                LanguageChanged?.Invoke(SelectedLanguage);
            };
            ResumeLayout(true);
        }

        private void RefreshLabels()
        {
            Text = Heading.Text = T("桌面设置", "Desktop settings");
            CloseButton.AccessibleName = T("关闭设置", "Close settings");
            layer.Text = placement.AccessibleName = T("窗口层级", "Window level");
            placement.SetLabels(T("置顶", "On top"), T("普通", "Normal"), T("置底", "Behind"));
            edge.Text = side.AccessibleName = T("收起位置", "Fold to");
            side.SetLabels(T("屏幕左侧", "Left edge"), T("屏幕右侧", "Right edge"));
            compact.AccessibleName = compact.Text = T("紧凑模式", "Compact view");
            opacityLabel.Text = opacity.AccessibleName = T("窗口不透明度", "Window opacity");
            ((Button)CancelButton).Text = T("取消", "Cancel");
            ((Button)AcceptButton).Text = T("保存", "Save");
        }

        internal void ApplyTo(DeskPreferences p)
        {
            p.Language = SelectedLanguage;
            p.Placement = placement.SelectedIndex == 0 ? "top" : placement.SelectedIndex == 2 ? "bottom" : "normal";
            p.Side = side.SelectedIndex == 0 ? "left" : "right";
            p.Compact = compact.Checked;
            p.Opacity = opacity.Value;
        }
    }

    internal sealed class DueWindow : Form
    {
        private readonly Label title, caption;
        private readonly Button complete, snooze, dismiss;
        internal Guid ReminderId { get; private set; }
        internal event Action<Guid> Complete, Snooze, Dismiss, Open;

        internal DueWindow(Icon icon)
        {
            AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
            Name = "dueWindow"; Font = Paper.Body;
            FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = false; TopMost = true; Icon = icon; BackColor = Paper.Surface; ForeColor = Paper.Ink;
            ClientSize = new Size(352, 158);
            caption = new Label { ForeColor = Paper.Muted, Font = Paper.Small,
                TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false };
            caption.SetBounds(18, 8, 316, 26);
            title = new Label { Name = "dueTitle", Font = Paper.RowEmphasis, AutoEllipsis = true,
                UseMnemonic = false, Cursor = Cursors.Hand };
            title.SetBounds(18, 39, 316, 61);
            title.Click += (sender, args) => Open?.Invoke(ReminderId);
            complete = new DialogAction(true) { Name = "dueComplete", Bounds = new Rectangle(18, 108, 73, 35) };
            snooze = new DialogAction(false) { Name = "dueSnooze", Bounds = new Rectangle(99, 108, 119, 35) };
            dismiss = new DialogAction(false) { Name = "dueDismiss", Bounds = new Rectangle(247, 108, 87, 35) };
            complete.Click += (sender, args) => Complete?.Invoke(ReminderId);
            snooze.Click += (sender, args) => Snooze?.Invoke(ReminderId);
            dismiss.Click += (sender, args) => Dismiss?.Invoke(ReminderId);
            Controls.AddRange(new Control[] { caption, title, complete, snooze, dismiss });
            RefreshLanguage();
        }

        internal void RefreshLanguage()
        {
            Text = AccessibleName = T("ReTime · 到点提醒", "ReTime · Reminder");
            caption.Text = Text;
            complete.AccessibleName = complete.Text = T("完成", "Done");
            snooze.AccessibleName = snooze.Text = T("稍后 10 分钟", "Snooze 10m");
            dismiss.AccessibleName = dismiss.Text = T("知道了", "Dismiss");
        }
        protected override bool ShowWithoutActivation { get { return true; } }
        // WS_EX_NOACTIVATE allows actions without taking focus from the user's work.
        protected override CreateParams CreateParams { get { var p=base.CreateParams; p.ExStyle|=0x08000000; return p; } }
        internal void Present(ReminderItem item, Rectangle workArea, bool left)
        {
            ReminderId=item.Id; title.Text=item.Title;
            var margin=(int)Math.Round(12*DeviceDpi/96.0);
            Location=new Point(left ? workArea.Left+margin : workArea.Right-Width-margin,workArea.Bottom-Height-margin);
            if (!Visible) Show();
        }
        protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); ControlPaint.DrawBorder(e.Graphics,ClientRectangle,Paper.Line,ButtonBorderStyle.Solid); }
    }
}
