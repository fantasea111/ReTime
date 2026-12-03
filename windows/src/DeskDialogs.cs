using System;
using System.Drawing;
using System.Windows.Forms;
using static ReTime.UiLanguage;

namespace ReTime
{
    internal abstract class DeskDialog : Form
    {
        protected DeskDialog(string caption, int height)
        {
            Text=caption; Font=Paper.Body; ForeColor=Paper.Ink; BackColor=Paper.Surface;
            AutoScaleDimensions=new SizeF(96,96); AutoScaleMode=AutoScaleMode.Dpi;
            ClientSize=new Size(330,height); FormBorderStyle=FormBorderStyle.FixedDialog;
            StartPosition=FormStartPosition.CenterParent; MaximizeBox=false; MinimizeBox=false;
            ShowInTaskbar=false;
        }
        protected T Place<T>(T control,int x,int y,int width,int height) where T:Control
        {
            control.SetBounds(x,y,width,height);
            Controls.Add(control);
            return control;
        }
        protected Label Caption(string text,int y) { return Place(new Label { Text=text, TextAlign=ContentAlignment.MiddleLeft },18,y,290,23); }
        protected void Footer(int y)
        {
            var cancel=Place(new Button { Text=T("取消", "Cancel"), DialogResult=DialogResult.Cancel },151,y,74,30);
            var save=Place(new Button { Name="saveButton", Text=T("保存", "Save"), DialogResult=DialogResult.OK },235,y,76,30);
            AcceptButton=save; CancelButton=cancel;
        }
    }

    internal sealed class EditReminderDialog : DeskDialog
    {
        private readonly TextBox name;
        private readonly CheckBox scheduled;
        private readonly DateTimePicker day, time;
        private readonly ComboBox mode;
        private bool manuallyScheduled, fillingSchedule;
        private string detectedTitle;
        private DateTime? selectedInstant;
        internal string ReminderTitle { get { return detectedTitle ?? name.Text.Trim(); } }
        internal bool IsQuiet { get { return mode.SelectedIndex==1; } }
        internal DateTime? DueTime
        {
            get
            {
                if(!scheduled.Checked) return null;
                return selectedInstant ?? day.Value.Date.AddHours(time.Value.Hour).AddMinutes(time.Value.Minute);
            }
        }
        internal EditReminderDialog(string title, DateTime? due, bool isNew, bool isQuiet) : base(isNew ? T("添加事项", "Add task") : T("编辑事项", "Edit task"),260)
        {
            Caption(T("事项名称", "Task name"),14);
            name=Place(new TextBox { Name="reminderTitle", AccessibleName=T("事项名称", "Task name"), Text=title ?? "", MaxLength=32767 },18,42,294,27);
            scheduled=Place(new CheckBox { Name="scheduled", Text=T("设置时间", "Set a time"), Checked=due.HasValue || isNew },18,82,280,25);
            selectedInstant=due;
            var initial=due ?? DateTime.Now.Date.AddMinutes(Math.Ceiling((DateTime.Now.TimeOfDay.TotalMinutes+1)/30)*30);
            day=Place(new DateTimePicker { Name="reminderDate", AccessibleName=T("事项日期", "Task date"), Format=DateTimePickerFormat.Custom, CustomFormat=T("yyyy'-'MM'-'dd", "MM'/'dd'/'yyyy") },18,118,169,28);
            time=Place(new DateTimePicker { Name="reminderTime", AccessibleName=T("事项时刻", "Task time"), Format=DateTimePickerFormat.Custom, CustomFormat="HH':'mm", ShowUpDown=true },202,118,110,28);
            if (initial>=day.MinDate && initial<=day.MaxDate) { day.Value=initial; time.Value=initial; }
            scheduled.CheckedChanged+=(s,e)=> {day.Enabled=time.Enabled=scheduled.Checked; TrackManualSchedule();};
            day.ValueChanged+=(s,e)=>TrackManualSchedule();
            time.ValueChanged+=(s,e)=>TrackManualSchedule();
            day.Enabled=time.Enabled=scheduled.Checked;
            var modeCaption=Caption(T("记事模式", "Task mode"),162); modeCaption.Width=92;
            mode=Place(new ComboBox { Name="itemMode", AccessibleName=T("记事模式", "Task mode"), DropDownStyle=ComboBoxStyle.DropDownList },118,161,194,28);
            mode.Items.AddRange(new object[]{T("提醒模式", "Remind"),T("安静模式", "Quiet")});
            mode.SelectedIndex=isQuiet ? 1 : 0;
            if(isNew)
            {
                name.TextChanged+=(s,e)=>DetectSchedule(initial);
                if(!due.HasValue && name.TextLength>0) DetectSchedule(initial);
            }
            Footer(209);
            Shown+=(s,e)=> { name.Focus(); name.SelectionStart=name.TextLength; };
        }
        private void TrackManualSchedule()
        {
            if(fillingSchedule) return;
            manuallyScheduled=true;
            detectedTitle=null;
            selectedInstant=null;
        }
        private void DetectSchedule(DateTime initial)
        {
            if(manuallyScheduled) return;
            var parsed=Agenda.Parse(name.Text,DateTime.Now);
            bool wasDetected=detectedTitle!=null;
            bool inRange=parsed.Due.HasValue && parsed.Due.Value>=day.MinDate && parsed.Due.Value<=day.MaxDate;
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
                    scheduled.Checked=false;
                    if(initial>=day.MinDate && initial<=day.MaxDate) { day.Value=initial; time.Value=initial; }
                }
            }
            finally { fillingSchedule=false; }
        }
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (DialogResult==DialogResult.OK)
            {
                if (ReminderTitle.Length==0) { e.Cancel=true; name.Focus(); }
                else if (DueTime.HasValue && TimeZoneInfo.Local.IsInvalidTime(DueTime.Value))
                { e.Cancel=true; MessageBox.Show(this,T("本地时钟会跳过这个时刻，请选择其他时间。", "The clock skips this local time. Choose another time."),T("提醒时间", "Reminder time"),MessageBoxButtons.OK,MessageBoxIcon.Information); }
            }
            base.OnFormClosing(e);
        }
    }

    internal sealed class DeskSettingsDialog : DeskDialog
    {
        private readonly ComboBox language, placement, side;
        private readonly CheckBox compact;
        private readonly TrackBar opacity;
        private readonly Label layer, edge, percent;
        internal event Action<string> LanguageChanged;
        private string SelectedLanguage { get { return language.SelectedIndex==1 ? English : Chinese; } }

        internal DeskSettingsDialog(DeskPreferences preferences) : base("",335)
        {
            var languageLabel=Caption("语言 / Language",16); languageLabel.Width=105;
            language=Place(new ComboBox { Name="languageChoice", AccessibleName=languageLabel.Text, DropDownStyle=ComboBoxStyle.DropDownList },126,16,186,28);
            language.Items.AddRange(new object[]{"简体中文","English"}); language.SelectedIndex=preferences.Language==English ? 1 : 0;
            layer=Caption("",59); layer.Width=105;
            placement=Place(new ComboBox { Name="placementChoice", DropDownStyle=ComboBoxStyle.DropDownList },126,59,186,28);
            placement.Items.AddRange(new object[]{"","",""});
            placement.SelectedIndex=preferences.Placement=="top" ? 0 : preferences.Placement=="bottom" ? 2 : 1;
            edge=Caption("",102); edge.Width=105;
            side=Place(new ComboBox { Name="sideChoice", DropDownStyle=ComboBoxStyle.DropDownList },126,102,186,28);
            side.Items.AddRange(new object[]{"",""}); side.SelectedIndex=preferences.Side=="left" ? 0 : 1;
            compact=Place(new CheckBox { Name="compactChoice", Checked=preferences.Compact },18,145,294,25);
            percent=Caption("",183);
            opacity=Place(new TrackBar { Name="opacityChoice", Minimum=50, Maximum=100,
                Value=Math.Max(50,Math.Min(100,preferences.Opacity)), TickFrequency=10, SmallChange=1, LargeChange=5 },15,213,302,43);
            Footer(280);
            opacity.ValueChanged+=(s,e)=>RefreshPercent();
            RefreshLabels();
            language.SelectedIndexChanged+=(s,e)=>
            {
                UiLanguage.Use(SelectedLanguage);
                RefreshLabels();
                if(LanguageChanged!=null) LanguageChanged(SelectedLanguage);
            };
        }

        private void RefreshPercent()
        {
            percent.Text=opacity.AccessibleName+"    "+opacity.Value+"%";
        }

        private void RefreshLabels()
        {
            int selectedPlacement=placement.SelectedIndex, selectedSide=side.SelectedIndex;
            Text=T("桌面设置", "Desktop settings");
            layer.Text=placement.AccessibleName=T("窗口层级", "Window level");
            placement.Items[0]=T("保持置顶", "Keep on top");
            placement.Items[1]=T("普通窗口", "Normal window");
            placement.Items[2]=T("固定置底", "Keep at bottom");
            edge.Text=side.AccessibleName=T("收起位置", "Fold to");
            side.Items[0]=T("屏幕左侧", "Left edge");
            side.Items[1]=T("屏幕右侧", "Right edge");
            placement.SelectedIndex=selectedPlacement;
            side.SelectedIndex=selectedSide;
            compact.Text=T("紧凑模式", "Compact view");
            opacity.AccessibleName=T("窗口不透明度", "Window opacity");
            RefreshPercent();
            ((Button)CancelButton).Text=T("取消", "Cancel");
            ((Button)AcceptButton).Text=T("保存", "Save");
        }

        internal void ApplyTo(DeskPreferences p)
        {
            p.Language=SelectedLanguage;
            p.Placement=placement.SelectedIndex==0 ? "top" : placement.SelectedIndex==2 ? "bottom" : "normal";
            p.Side=side.SelectedIndex==0 ? "left" : "right"; p.Compact=compact.Checked; p.Opacity=opacity.Value;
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
            AutoScaleDimensions=new SizeF(96,96); AutoScaleMode=AutoScaleMode.Dpi;
            Name="dueWindow"; Font=Paper.Body;
            FormBorderStyle=FormBorderStyle.None; StartPosition=FormStartPosition.Manual;
            ShowInTaskbar=false; TopMost=true; Icon=icon; BackColor=Paper.Surface; ForeColor=Paper.Ink;
            ClientSize=new Size(316,119);
            caption=new Label { ForeColor=Paper.Muted, Font=Paper.Small, AutoSize=false };
            caption.SetBounds(13,9,285,20); Controls.Add(caption);
            title=new Label { Name="dueTitle", Font=Paper.Row, AutoEllipsis=true, Cursor=Cursors.Hand };
            title.SetBounds(13,32,289,38); Controls.Add(title);
            title.Click+=(s,e)=>{ if(Open!=null) Open(ReminderId); };
            complete=Paper.TextButton("dueComplete","",(s,e)=> { if(Complete!=null) Complete(ReminderId); });
            snooze=Paper.TextButton("dueSnooze","",(s,e)=>{ if(Snooze!=null) Snooze(ReminderId); });
            dismiss=Paper.TextButton("dueDismiss","",(s,e)=>{ if(Dismiss!=null) Dismiss(ReminderId); });
            complete.SetBounds(8,78,55,31); snooze.SetBounds(70,78,110,31); dismiss.SetBounds(237,78,69,31);
            Controls.AddRange(new Control[]{complete,snooze,dismiss});
            RefreshLanguage();
        }
        internal void RefreshLanguage()
        {
            Text=AccessibleName=T("ReTime · 到点提醒", "ReTime · Reminder");
            caption.Text=T("ReTime  /  到点提醒", "ReTime  /  Reminder");
            complete.AccessibleName=complete.Text=T("完成", "Done");
            snooze.AccessibleName=snooze.Text=T("稍后 10 分钟", "Snooze 10m");
            dismiss.AccessibleName=dismiss.Text=T("知道了", "Dismiss");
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
