using System;
using System.Drawing;
using System.Windows.Forms;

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
            var cancel=Place(new Button { Text="取消", DialogResult=DialogResult.Cancel },151,y,74,30);
            var save=Place(new Button { Name="saveButton", Text="保存", DialogResult=DialogResult.OK },235,y,76,30);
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
        internal EditReminderDialog(string title, DateTime? due, bool isNew, bool isQuiet) : base(isNew ? "添加事项" : "编辑事项",260)
        {
            Caption("事项名称",14);
            name=Place(new TextBox { Name="reminderTitle", AccessibleName="事项名称", Text=title ?? "", MaxLength=32767 },18,42,294,27);
            scheduled=Place(new CheckBox { Name="scheduled", Text="设置事项时间", Checked=due.HasValue || isNew },18,82,280,25);
            selectedInstant=due;
            var initial=due ?? DateTime.Now.Date.AddMinutes(Math.Ceiling((DateTime.Now.TimeOfDay.TotalMinutes+1)/30)*30);
            day=Place(new DateTimePicker { Name="reminderDate", AccessibleName="事项日期", Format=DateTimePickerFormat.Custom, CustomFormat="yyyy-MM-dd" },18,118,169,28);
            time=Place(new DateTimePicker { Name="reminderTime", AccessibleName="事项时刻", Format=DateTimePickerFormat.Custom, CustomFormat="HH:mm", ShowUpDown=true },202,118,110,28);
            if (initial>=day.MinDate && initial<=day.MaxDate) { day.Value=initial; time.Value=initial; }
            scheduled.CheckedChanged+=(s,e)=> {day.Enabled=time.Enabled=scheduled.Checked; TrackManualSchedule();};
            day.ValueChanged+=(s,e)=>TrackManualSchedule();
            time.ValueChanged+=(s,e)=>TrackManualSchedule();
            day.Enabled=time.Enabled=scheduled.Checked;
            var modeCaption=Caption("记事模式",162); modeCaption.Width=92;
            mode=Place(new ComboBox { Name="itemMode", AccessibleName="记事模式", DropDownStyle=ComboBoxStyle.DropDownList },118,161,194,28);
            mode.Items.AddRange(new object[]{"提醒模式","安静模式"});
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
                { e.Cancel=true; MessageBox.Show(this,"本地时钟会跳过这个时刻，请选择其他时间。","提醒时间",MessageBoxButtons.OK,MessageBoxIcon.Information); }
            }
            base.OnFormClosing(e);
        }
    }

    internal sealed class DeskSettingsDialog : DeskDialog
    {
        private readonly ComboBox placement, side;
        private readonly CheckBox compact;
        private readonly TrackBar opacity;
        internal DeskSettingsDialog(DeskPreferences preferences) : base("桌面设置",290)
        {
            var layer=Caption("窗口层级",16); layer.Width=92;
            placement=Place(new ComboBox { Name="placementChoice", AccessibleName="窗口层级", DropDownStyle=ComboBoxStyle.DropDownList },118,16,194,28);
            placement.Items.AddRange(new object[] {"保持置顶","普通窗口","固定置底"});
            placement.SelectedIndex=preferences.Placement=="top" ? 0 : preferences.Placement=="bottom" ? 2 : 1;
            var edge=Caption("收起位置",59); edge.Width=92;
            side=Place(new ComboBox { Name="sideChoice", AccessibleName="收起位置", DropDownStyle=ComboBoxStyle.DropDownList },118,59,194,28);
            side.Items.AddRange(new object[] {"屏幕左侧","屏幕右侧"}); side.SelectedIndex=preferences.Side=="left" ? 0 : 1;
            compact=Place(new CheckBox { Name="compactChoice", Text="紧凑模式", Checked=preferences.Compact },18,103,294,25);
            var percent=Caption("窗口不透明度",141);
            opacity=Place(new TrackBar { Name="opacityChoice", AccessibleName="窗口不透明度", Minimum=50, Maximum=100,
                Value=Math.Max(50,Math.Min(100,preferences.Opacity)), TickFrequency=10, SmallChange=1, LargeChange=5 },15,171,302,43);
            percent.Text="窗口不透明度    "+opacity.Value+"%";
            opacity.ValueChanged+=(s,e)=>percent.Text="窗口不透明度    "+opacity.Value+"%";
            Footer(238);
        }
        internal void ApplyTo(DeskPreferences p)
        {
            p.Placement=placement.SelectedIndex==0 ? "top" : placement.SelectedIndex==2 ? "bottom" : "normal";
            p.Side=side.SelectedIndex==0 ? "left" : "right"; p.Compact=compact.Checked; p.Opacity=opacity.Value;
        }
    }

    internal sealed class DueWindow : Form
    {
        private readonly Label title;
        internal Guid ReminderId { get; private set; }
        internal event Action<Guid> Complete, Snooze, Dismiss, Open;
        internal DueWindow(Icon icon)
        {
            AutoScaleDimensions=new SizeF(96,96); AutoScaleMode=AutoScaleMode.Dpi;
            Text="ReTime · 到点提醒"; Name="dueWindow"; AccessibleName=Text; Font=Paper.Body;
            FormBorderStyle=FormBorderStyle.None; StartPosition=FormStartPosition.Manual;
            ShowInTaskbar=false; TopMost=true; Icon=icon; BackColor=Paper.Surface; ForeColor=Paper.Ink;
            ClientSize=new Size(316,119);
            var caption=new Label { Text="ReTime  /  到点提醒", ForeColor=Paper.Muted, Font=Paper.Small, AutoSize=false };
            caption.SetBounds(13,9,285,20); Controls.Add(caption);
            title=new Label { Name="dueTitle", Font=Paper.Row, AutoEllipsis=true, Cursor=Cursors.Hand };
            title.SetBounds(13,32,289,38); Controls.Add(title);
            title.Click+=(s,e)=>{ if(Open!=null) Open(ReminderId); };
            var complete=Paper.TextButton("dueComplete","完成",(s,e)=> { if(Complete!=null) Complete(ReminderId); });
            var snooze=Paper.TextButton("dueSnooze","稍后 10 分钟",(s,e)=>{ if(Snooze!=null) Snooze(ReminderId); });
            var dismiss=Paper.TextButton("dueDismiss","知道了",(s,e)=>{ if(Dismiss!=null) Dismiss(ReminderId); });
            complete.SetBounds(8,78,55,31); snooze.SetBounds(70,78,110,31); dismiss.SetBounds(237,78,69,31);
            Controls.AddRange(new Control[]{complete,snooze,dismiss});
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
