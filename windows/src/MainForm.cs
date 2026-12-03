using System;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;

namespace ReTime
{
    internal sealed class MainForm : Form
    {
        private readonly ReTimeStore store;
        private readonly DeskPreferences prefs;
        private readonly Panel board = new Panel(), header = new Panel(), alertBar = new Panel();
        private readonly Label brand = new Label(), empty = new Label(), hint = new Label(), alertTitle = new Label();
        private readonly PictureBox brandIcon = new PictureBox();
        private readonly CaptureBox entry = new CaptureBox();
        private readonly ReminderList list = new ReminderList();
        private readonly Button rail, pending, completed, later, dismiss, undo, captureMode;
        private readonly MarkButton foldButton, layerButton, settingsButton, compactButton, calendarButton, enterButton;
        private readonly ToolTip tips = new ToolTip { ShowAlways = true };
        private readonly NotifyIcon tray = new NotifyIcon();
        private readonly ContextMenuStrip trayMenu = new ContextMenuStrip();
        private readonly Timer clock = new Timer { Interval = 1000 };
        private readonly Timer saveDelay = new Timer { Interval = 450 };
        private readonly DueWindow dueWindow;
        private bool showDone, ready, positioning, temporaryFront, dialogOpen, prefsDirty, closed;
        private ReminderItem alert;
        private Guid? balloonItem;
        private string lastAlert, feedback = "";
        private DateTime feedbackEnds, lastMinute;
        private Point? dragOrigin;
        private Point dragStart;

        public MainForm(ReTimeStore store)
        {
            this.store = store;
            prefs = store.Settings;
            Name = "mainBoard"; Text = "ReTime · 桌面提醒"; AccessibleName = Text;
            AutoScaleMode = AutoScaleMode.None; Font = Paper.Body; ForeColor = Paper.Ink;
            BackColor = Paper.Surface; FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = true; KeyPreview = true; DoubleBuffered = true;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath) ?? SystemIcons.Application;
            MaximumSize = Size.Empty;
            board.BackColor = header.BackColor = Paper.Surface;
            brand.Name = "brandName"; brand.Text = "ReTime"; brand.Font = Paper.Brand;
            brand.AutoSize = true; brand.TextAlign = ContentAlignment.MiddleLeft;
            brandIcon.Image = Icon.ToBitmap(); brandIcon.SizeMode = PictureBoxSizeMode.Zoom;
            AttachDrag(header); AttachDrag(brand); AttachDrag(brandIcon);
            pending = Paper.TextButton("pendingTab","待办",(s,e)=>SwitchTab(false));
            completed = Paper.TextButton("completedTab","已完成",(s,e)=>SwitchTab(true));
            foldButton = new MarkButton("foldButton","收起到屏幕边缘",Mark.FoldRight,(s,e)=>FoldBoard());
            layerButton = new MarkButton("placementButton","窗口层级",Mark.Top,(s,e)=>ChangePlacement(prefs.Placement=="bottom" ? "top" : "bottom"));
            compactButton = new MarkButton("compactButton","紧凑模式",Mark.Compact,(s,e)=>{ prefs.Compact=!prefs.Compact; ApplyGeometry(); MarkPreferences(); });
            settingsButton = new MarkButton("settingsButton","桌面设置",Mark.Settings,(s,e)=>OpenSettings());
            tips.SetToolTip(settingsButton,"桌面设置"); tips.SetToolTip(foldButton,"收起到屏幕边缘");
            header.Controls.AddRange(new Control[]{brandIcon,brand,pending,completed,compactButton,settingsButton,layerButton,foldButton});
            header.Paint+=(s,e)=>PaintHeader(e.Graphics);
            alertBar.BackColor=Paper.Hover;
            alertTitle.Font=Paper.Body; alertTitle.AutoEllipsis=true;
            alertTitle.TextAlign=ContentAlignment.MiddleLeft; alertTitle.Cursor=Cursors.Hand;
            alertTitle.Click+=(s,e)=> { if(alert!=null) EditItem(alert); };
            later=Paper.TextButton("alertSnooze","稍后 10 分钟",(s,e)=>{ if(alert!=null) Alter(()=>store.Snooze(alert.Id,10),"已延后 10 分钟"); });
            dismiss=Paper.TextButton("alertDismiss","知道了",(s,e)=>{ if(alert!=null) Alter(()=>store.Acknowledge(alert.Id),"已收起提醒"); });
            later.BackColor=dismiss.BackColor=Paper.Hover;
            alertBar.Controls.AddRange(new Control[]{alertTitle,later,dismiss});
            list.OnEdit+=EditItem;
            list.OnMore+=ShowItemMenu;
            list.OnToggle+=item=>Alter(()=>store.Toggle(item.Id),item.CompletedAt.HasValue ? "已恢复到待办" : "已完成");
            empty.Name="emptyMessage"; empty.ForeColor=Paper.Muted; empty.TextAlign=ContentAlignment.MiddleCenter;
            hint.Name="capturePreview"; hint.Font=Paper.Small; hint.ForeColor=Paper.Muted; hint.AutoEllipsis=true;
            hint.TextAlign=ContentAlignment.MiddleLeft;
            undo=Paper.TextButton("undoButton","撤销",(s,e)=>Undo());
            tips.SetToolTip(undo,"撤销上一次事项操作  Ctrl+Z");
            captureMode=Paper.TextButton("captureMode","提醒模式",(s,e)=>
            {
                SetCaptureMode(!prefs.QuietByDefault);
                entry.Focus();
            });
            captureMode.Font=Paper.Small;
            calendarButton=new MarkButton("scheduleButton","选择事项日期与时间",Mark.Calendar,(s,e)=>EditItem(null));
            enterButton=new MarkButton("addButton","添加事项",Mark.Enter,(s,e)=>Submit());
            tips.SetToolTip(calendarButton,"选择日期与时间"); tips.SetToolTip(enterButton,"添加事项（回车）");
            entry.Name="captureInput"; entry.AccessibleName="时间和事项";
            entry.AccessibleDescription="例如明天九点开会。按回车保存。";
            entry.Font=Paper.Row; entry.BorderStyle=BorderStyle.None; entry.BackColor=Paper.Surface; entry.ForeColor=Paper.Ink;
            entry.Text=prefs.Draft ?? "";
            entry.TextChanged+=(s,e)=>{ prefs.Draft=entry.Text; feedback=""; MarkPreferences(); UpdateHint(); };
            entry.KeyDown+=(s,e)=>{ if(e.KeyCode==Keys.Enter && !entry.IsComposing && !e.Control && !e.Alt)
                { e.SuppressKeyPress=true; Submit(); } };
            entry.HandleCreated+=(s,e)=>SetCue(entry.Handle,0x1501,new IntPtr(1),"记一件事，例如：明天下午三点开会");
            board.Paint+=(s,e)=>{ using(var pen=new Pen(Paper.Line)) e.Graphics.DrawLine(pen,P(12),hint.Top-P(3),board.Width-P(12),hint.Top-P(3)); };
            board.Controls.AddRange(new Control[]{header,alertBar,list,empty,captureMode,hint,undo,calendarButton,entry,enterButton});
            rail=Paper.TextButton("edgeRail","ReTime",(s,e)=>RevealBoard()); rail.Font=Paper.Small;
            rail.Paint+=DrawRail;
            rail.AccessibleName="展开 ReTime 提醒清单";
            Controls.AddRange(new Control[]{board,rail});
            dueWindow=new DueWindow(Icon);
            dueWindow.Complete+=id=>Alter(()=>store.Toggle(id),"已完成");
            dueWindow.Snooze+=id=>Alter(()=>store.Snooze(id,10),"已延后 10 分钟");
            dueWindow.Dismiss+=id=>Alter(()=>store.Acknowledge(id),"已收起提醒");
            dueWindow.Open+=id=> { var item=store.Pending.FirstOrDefault(x=>x.Id==id); if(item!=null) { RevealBoard(); EditItem(item); } };
            trayMenu.Items.Add("展开提醒清单",null,(s,e)=>RevealBoard());
            trayMenu.Items.Add("快速记一件",null,(s,e)=>{ RevealBoard(); entry.Focus(); });
            trayMenu.Items.Add("将清单置顶",null,(s,e)=>{ ChangePlacement("top"); RevealBoard(); });
            trayMenu.Items.Add("收起到屏幕边缘",null,(s,e)=>FoldBoard());
            trayMenu.Items.Add(new ToolStripSeparator());
            trayMenu.Items.Add("退出 ReTime",null,(s,e)=>Close());
            tray.Icon=Icon; tray.Text="ReTime · 桌面提醒"; tray.ContextMenuStrip=trayMenu; tray.Visible=true;
            tray.MouseClick+=(s,e)=>{ if(e.Button==MouseButtons.Left) RevealBoard(); };
            tray.BalloonTipClicked+=(s,e)=>
            {
                if (!store.Due(DateTime.Now).Any(item=>item.Id==balloonItem)) return;
                RevealBoard();
                SwitchTab(false);
                for (int i=0; i<list.Items.Count; i++)
                    if (((ReminderItem)list.Items[i]).Id == balloonItem) { list.SelectedIndex=i; break; }
            };
            saveDelay.Tick+=(s,e)=>{ saveDelay.Stop(); SavePreferences(); };
            clock.Tick+=(s,e)=>TickClock();
            ready=true; ApplyGeometry(); UpdateList(); UpdateHint();
            SystemEvents.DisplaySettingsChanged+=DisplayChanged;
        }

        private int P(int value) { return (int)Math.Round(value*DeviceDpi/96.0); }
        private void BoundsOf(Control c,int x,int y,int w,int h) { c.SetBounds(P(x),P(y),Math.Max(1,P(w)),Math.Max(1,P(h))); }

        private void Arrange()
        {
            if(!ready || positioning) return;
            int w=(int)Math.Round(ClientSize.Width*96.0/DeviceDpi), h=(int)Math.Round(ClientSize.Height*96.0/DeviceDpi);
            board.SetBounds(1,1,Math.Max(1,ClientSize.Width-2),Math.Max(1,ClientSize.Height-2));
            rail.Bounds=ClientRectangle;
            if(prefs.Folded) return;
            int inner=w-2;
            BoundsOf(header,0,0,inner,48);
            BoundsOf(brandIcon,12,14,20,20);
            brand.Location = new Point(P(35), (header.Height - brand.Height) / 2);
            int firstTab = (int)Math.Ceiling(brand.Right * 96.0 / DeviceDpi) + 7;
            BoundsOf(pending,firstTab,6,52,36); BoundsOf(completed,firstTab+55,6,72,36);
            BoundsOf(compactButton,inner-132,8,29,32); BoundsOf(settingsButton,inner-101,8,29,32);
            BoundsOf(layerButton,inner-70,8,29,32); BoundsOf(foldButton,inner-39,8,29,32);
            bool alertVisible=alert!=null;
            int alertHeight=alertVisible ? 41 : 0;
            alertBar.Visible=alertVisible;
            BoundsOf(alertBar,10,48,inner-20,alertHeight);
            BoundsOf(alertTitle,7,1,inner-184,39); BoundsOf(later,inner-178,3,89,34); BoundsOf(dismiss,inner-86,3,62,34);
            int footer=h-68;
            BoundsOf(list,12,49+alertHeight,inner-24,Math.Max(1,footer-52-alertHeight));
            empty.Bounds=list.Bounds;
            BoundsOf(captureMode,9,footer,71,23);
            BoundsOf(hint,85,footer+1,inner-151,21); BoundsOf(undo,inner-64,footer,50,23);
            BoundsOf(calendarButton,9,footer+24,32,31); BoundsOf(entry,46,footer+29,inner-96,27);
            BoundsOf(enterButton,inner-43,footer+24,32,31);
            header.Invalidate(); board.Invalidate(); list.ApplyDpi();
        }

        private void PaintHeader(Graphics g)
        {
            using(var rule=new Pen(Paper.Line)) g.DrawLine(rule,P(12),header.Height-1,header.Width-P(12),header.Height-1);
            var active=showDone ? completed : pending;
            using(var rule=new Pen(Paper.Ink,Math.Max(2,P(2)))) g.DrawLine(rule,active.Left+P(4),header.Height-P(3),active.Right-P(4),header.Height-P(3));
        }

        private void DrawRail(object sender,PaintEventArgs e)
        {
            var g=e.Graphics; g.Clear(Paper.Surface);
            ControlPaint.DrawBorder(g,rail.ClientRectangle,Paper.Line,ButtonBorderStyle.Solid);
            if(brandIcon.Image!=null) g.DrawImage(brandIcon.Image,new Rectangle((rail.Width-P(17))/2,P(7),P(17),P(17)));
            string text=alert==null ? "ReTime" : "到点";
            var state=g.Save(); g.TranslateTransform(rail.Width/2f,rail.Height/2f+P(5)); g.RotateTransform(prefs.Side=="left" ? 90 : -90);
            using(var brush=new SolidBrush(Paper.Ink))
            using(var format=new StringFormat { Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center })
                g.DrawString(text,Paper.Small,brush,new PointF(0,0),format);
            g.Restore(state);
            TextRenderer.DrawText(g,prefs.Side=="left" ? "›" : "‹",Paper.Body,new Rectangle(0,rail.Height-P(21),rail.Width,P(19)),Paper.Ink,TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine);
        }

        private void AttachDrag(Control c)
        {
            c.MouseDown+=(s,e)=>{ if(e.Button==MouseButtons.Left) { dragOrigin=Cursor.Position; dragStart=Location; c.Capture=true; } };
            c.MouseMove+=(s,e)=>{ if(dragOrigin.HasValue && e.Button==MouseButtons.Left)
                { var mouse=Cursor.Position; Location=new Point(dragStart.X+mouse.X-dragOrigin.Value.X,dragStart.Y+mouse.Y-dragOrigin.Value.Y); } };
            c.MouseUp+=(s,e)=>{ if(dragOrigin.HasValue) { dragOrigin=null; c.Capture=false; RememberPosition(); } };
            c.DoubleClick+=(s,e)=>{ dragOrigin=null; c.Capture=false; FoldBoard(); };
            tips.SetToolTip(c,"拖动窗口，双击收起");
        }

        private void ApplyGeometry()
        {
            if(!ready) return;
            positioning=true;
            var screen=dragOrigin.HasValue ? Screen.FromPoint(Cursor.Position) : prefs.X.HasValue && prefs.Y.HasValue
                ? Screen.FromPoint(new Point(prefs.X.Value+P(45),prefs.Y.Value+P(25))) : Screen.PrimaryScreen;
            var a=screen.WorkingArea;
            var size=new Size(Math.Min(a.Width,P(prefs.Folded ? 31 : 428)),Math.Min(a.Height,P(prefs.Folded ? 101 : prefs.Compact ? 251 : 376)));
            int x=dragOrigin.HasValue ? Left : prefs.X ?? a.Right-P(452);
            int y=dragOrigin.HasValue ? Top : prefs.Y ?? a.Top+P(28);
            if(prefs.Folded) { x=prefs.Side=="left" ? a.Left : a.Right-size.Width; y+=(P(prefs.Compact ? 251 : 376)-size.Height)/2; }
            x=Math.Max(a.Left,Math.Min(x,a.Right-size.Width)); y=Math.Max(a.Top,Math.Min(y,a.Bottom-size.Height));
            SetBounds(x,y,size.Width,size.Height);
            rail.Visible=prefs.Folded; board.Visible=!prefs.Folded;
            if(prefs.Folded) rail.BringToFront();
            Opacity=Math.Max(50,Math.Min(100,prefs.Opacity))/100.0;
            positioning=false;
            Arrange(); ApplyLayer(); RefreshTools();
        }
        private void RememberPosition()
        {
            if(!ready || positioning || prefs.Folded || WindowState!=FormWindowState.Normal) return;
            prefs.X=Left; prefs.Y=Top; MarkPreferences();
        }
        internal void FoldBoard()
        {
            if(!prefs.Folded) RememberPosition();
            temporaryFront=false; prefs.Folded=true; ApplyGeometry(); MarkPreferences(); UpdateAlerts();
        }
        public void RevealBoard()
        {
            if(IsDisposed || closed) return;
            if(InvokeRequired) { BeginInvoke(new Action(RevealBoard)); return; }
            if(WindowState==FormWindowState.Minimized) WindowState=FormWindowState.Normal;
            bool wasFolded=prefs.Folded;
            prefs.Folded=false; temporaryFront=prefs.Placement=="bottom";
            ApplyGeometry();
            if(!Visible) Show();
            // Put the normal (or pinned) board in front for this deliberate interaction.
            if(IsHandleCreated) SetWindowPos(Handle,TopMost ? new IntPtr(-1) : IntPtr.Zero,0,0,0,0,NoMove|NoSize|NoActivate);
            Activate(); BringToFront();
            if(wasFolded) MarkPreferences();
            dueWindow.Hide();
        }

        private void ChangePlacement(string mode)
        {
            prefs.Placement=mode; temporaryFront=false; ApplyLayer(); RefreshTools(); MarkPreferences(); UpdateAlerts();
        }
        private void RefreshTools()
        {
            string layer=prefs.Placement=="top" ? "置顶" : prefs.Placement=="bottom" ? "置底" : "普通";
            string next=prefs.Placement=="bottom" ? "置顶" : "置底";
            layerButton.Mark=prefs.Placement=="top" ? Mark.Top : prefs.Placement=="bottom" ? Mark.Bottom : Mark.Normal;
            layerButton.AccessibleName="窗口层级，当前"+layer+"，点击"+next; tips.SetToolTip(layerButton,layerButton.AccessibleName);
            compactButton.Mark=prefs.Compact ? Mark.Expand : Mark.Compact;
            compactButton.AccessibleName=prefs.Compact ? "展开完整清单" : "切换为紧凑悬浮";
            tips.SetToolTip(compactButton,compactButton.AccessibleName);
            foldButton.Mark=prefs.Side=="left" ? Mark.FoldLeft : Mark.FoldRight;
            rail.Invalidate();
        }

        private const uint NoSize=1, NoMove=2, NoZOrder=4, NoActivate=16;
        [StructLayout(LayoutKind.Sequential)]
        private struct WindowPos { internal IntPtr Window, After; internal int X,Y,W,H; internal uint Flags; }
        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr w,IntPtr after,int x,int y,int cx,int cy,uint flags);
        [DllImport("user32.dll", CharSet=CharSet.Unicode,EntryPoint="SendMessageW")]
        private static extern IntPtr SetCue(IntPtr w,int message,IntPtr visible,string cue);
        private bool ShouldStayBottom { get { return ready && !prefs.Folded && prefs.Placement=="bottom" && !temporaryFront; } }
        private void ApplyLayer()
        {
            if(!IsHandleCreated) return;
            bool pin=prefs.Folded || prefs.Placement=="top";
            if(TopMost!=pin) TopMost=pin;
            if(ShouldStayBottom) SetWindowPos(Handle,new IntPtr(1),0,0,0,0,NoMove|NoSize|NoActivate);
        }
        protected override bool ShowWithoutActivation { get { return ready && (prefs.Folded || ShouldStayBottom); } }
        protected override void WndProc(ref Message m)
        {
            if(m.Msg==0x0046 && m.LParam!=IntPtr.Zero && ShouldStayBottom) // WM_WINDOWPOSCHANGING
            {
                var pos=(WindowPos)Marshal.PtrToStructure(m.LParam,typeof(WindowPos));
                if((pos.Flags&NoZOrder)==0) { pos.After=new IntPtr(1); Marshal.StructureToPtr(pos,m.LParam,false); }
            }
            base.WndProc(ref m);
        }
        protected override void OnDeactivate(EventArgs e)
        {
            base.OnDeactivate(e);
            if(!ready || closed) return;
            if(temporaryFront && !dialogOpen && !trayMenu.Visible) { temporaryFront=false; ApplyLayer(); }
        }
        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            ApplyGeometry();
            UpdateAlerts();
            if (!prefs.Folded && !ShouldStayBottom) entry.Focus();
            clock.Start();
        }
        protected override void OnDpiChanged(DpiChangedEventArgs e)
        {
            base.OnDpiChanged(e);
            if(ready && !positioning && IsHandleCreated) BeginInvoke(new Action(ApplyGeometry));
        }
        private void DisplayChanged(object sender, EventArgs e)
        {
            if(!closed && IsHandleCreated) { try { BeginInvoke(new Action(ApplyGeometry)); } catch(InvalidOperationException) {} }
        }

        private void SwitchTab(bool done) { showDone=done; UpdateList(); }
        private void UpdateList()
        {
            var p=store.Pending; var c=store.Completed;
            pending.Text="待办 "+CountText(p.Count); completed.Text="已完成 "+CountText(c.Count);
            pending.AccessibleName="待办 "+p.Count; completed.AccessibleName="已完成 "+c.Count;
            list.Done=showDone;
            var current=list.SelectedItem as ReminderItem;
            int top=list.Items.Count>0 ? list.TopIndex : 0;
            list.BeginUpdate();
            try
            {
                list.Items.Clear();
                foreach(var item in showDone ? c : p) list.Items.Add(item);
                if(current!=null) for(int i=0;i<list.Items.Count;i++) if(((ReminderItem)list.Items[i]).Id==current.Id) { list.SelectedIndex=i; break; }
                if(list.Items.Count>0) list.TopIndex=Math.Max(0,Math.Min(top,list.Items.Count-1));
            }
            finally { list.EndUpdate(); }
            empty.Text=showDone ? "完成的事项会出现在这里" : "清单已清空";
            empty.Visible=list.Items.Count==0; list.Visible=list.Items.Count!=0;
            undo.Visible=store.CanUndo;
            header.Invalidate(); UpdateAlerts(); UpdateHint();
        }
        private static string CountText(int n) { return n>99 ? "99+" : n.ToString(); }
        private void SetCaptureMode(bool quiet)
        {
            if(prefs.QuietByDefault==quiet) return;
            prefs.QuietByDefault=quiet;
            feedback="";
            MarkPreferences(); UpdateHint(); SavePreferences();
        }
        private void UpdateHint()
        {
            if(!ready) return;
            var result=Agenda.Parse(entry.Text,DateTime.Now);
            bool hasText=!string.IsNullOrWhiteSpace(entry.Text);
            captureMode.Text=prefs.QuietByDefault ? "安静模式" : "提醒模式";
            captureMode.AccessibleName=captureMode.Text;
            string modeHelp=prefs.QuietByDefault ? "保留事项时间，到点不提醒。点击切换为提醒模式。" : "识别事项时间，到点提醒。点击切换为安静模式。";
            captureMode.AccessibleDescription=modeHelp; tips.SetToolTip(captureMode,modeHelp);
            hint.Text=feedback.Length>0 && DateTime.Now<feedbackEnds ? feedback : !hasText ? "" :
                !string.IsNullOrEmpty(result.Error) ? result.Error : result.Due.HasValue ?
                Agenda.Stamp(result.Due.Value,DateTime.Now)+(prefs.QuietByDefault ? " · 不提醒" : " · 到点提醒") : "仅记录，不设提醒";
            tips.SetToolTip(hint,hint.Text);
            enterButton.Enabled=hasText && string.IsNullOrEmpty(result.Error) && !string.IsNullOrWhiteSpace(result.Title);
        }
        private void Submit()
        {
            var r=Agenda.Parse(entry.Text,DateTime.Now);
            if(!string.IsNullOrEmpty(r.Error) || string.IsNullOrWhiteSpace(r.Title)) { UpdateHint(); return; }
            if(Alter(()=>store.Add(r.Title,r.Due,prefs.QuietByDefault),"已添加"))
            {
                entry.Clear(); prefs.Draft=""; SavePreferences(); showDone=false; UpdateList(); Feedback("已添加"); entry.Focus();
            }
        }
        private void EditItem(ReminderItem item)
        {
            if(dialogOpen) return;
            var parsed=Agenda.Parse(entry.Text,DateTime.Now);
            using(var dlg=new EditReminderDialog(item==null ? parsed.Title : item.Title,item==null ? parsed.Due : item.Due,
                item==null,item==null ? prefs.QuietByDefault : item.IsQuiet))
            {
                if(ShowDeskDialog(dlg)!=DialogResult.OK) return;
                if(item!=null) Alter(()=>store.Edit(item.Id,dlg.ReminderTitle,dlg.DueTime,dlg.IsQuiet),"已保存");
                else if(Alter(()=>store.Add(dlg.ReminderTitle,dlg.DueTime,dlg.IsQuiet),"已添加"))
                { entry.Clear(); SetCaptureMode(dlg.IsQuiet); SavePreferences(); showDone=false; UpdateList(); Feedback("已添加"); }
            }
        }
        private DialogResult ShowDeskDialog(Form dialog)
        {
            dialogOpen=true;
            try { return dialog.ShowDialog(this); }
            finally { dialogOpen=false; }
        }
        private void OpenSettings()
        {
            if(dialogOpen) return;
            using(var dlg=new DeskSettingsDialog(prefs))
            {
                if(ShowDeskDialog(dlg)!=DialogResult.OK) return;
                dlg.ApplyTo(prefs); temporaryFront=false; ApplyGeometry(); MarkPreferences(); SavePreferences(); UpdateAlerts();
            }
        }
        private void ShowItemMenu(ReminderItem item,Point at)
        {
            var menu=new ContextMenuStrip();
            menu.Items.Add("编辑事项",null,(s,e)=>EditItem(item));
            menu.Items.Add(item.CompletedAt.HasValue ? "恢复到待办" : "标为完成",null,(s,e)=>Alter(()=>store.Toggle(item.Id),"已更新"));
            if(!item.CompletedAt.HasValue && !item.IsQuiet) menu.Items.Add("稍后 10 分钟",null,(s,e)=>Alter(()=>store.Snooze(item.Id,10),"已延后 10 分钟"));
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add("删除事项",null,(s,e)=>Alter(()=>store.Remove(item.Id),"已删除，可撤销"));
            menu.Closed+=(s,e)=>BeginInvoke(new Action(menu.Dispose));
            menu.Show(list,at);
        }
        private bool Alter(Action action,string message)
        {
            try { action(); UpdateList(); Feedback(message); return true; }
            catch(Exception ex) { ShowError(ex); return false; }
        }
        private void Undo() { if(store.CanUndo) Alter(()=>store.Undo(),"已撤销"); }
        private void Feedback(string value) { feedback=value; feedbackEnds=DateTime.Now.AddSeconds(4); UpdateHint(); }
        private void ShowError(Exception ex)
        {
            MessageBox.Show(this,"无法保存这次更改。\r\n"+ex.Message,"ReTime",MessageBoxButtons.OK,MessageBoxIcon.Warning);
        }
        private void MarkPreferences() { if(!ready) return; prefsDirty=true; saveDelay.Stop(); saveDelay.Start(); }
        private bool SavePreferences()
        {
            if(!prefsDirty) return true;
            try { store.SaveSettings(prefs); prefsDirty=false; return true; }
            catch(Exception ex) { Feedback("偏好设置保存失败"); tips.SetToolTip(hint,ex.Message); return false; }
        }
        private void TickClock()
        {
            var now=DateTime.Now; UpdateAlerts();
            if(now.Minute!=lastMinute.Minute || now.Date!=lastMinute.Date) { lastMinute=now; list.Invalidate(); UpdateHint(); }
            if(feedback.Length>0 && now>=feedbackEnds) { feedback=""; UpdateHint(); }
        }
        private void UpdateAlerts()
        {
            if(!ready || closed) return;
            var due=store.Due(DateTime.Now);
            var current=due.FirstOrDefault();
            bool changeLayout=(alert==null)!=(current==null);
            alert=current;
            if(changeLayout) Arrange();
            if(alert==null)
            {
                lastAlert=null; dueWindow.Hide(); rail.Invalidate();
                rail.AccessibleName="展开 ReTime 提醒清单";
                if(tray.Text!="ReTime · 桌面提醒") tray.Text="ReTime · 桌面提醒"; return;
            }
            string currentKey=alert.Id.ToString("N")+"@"+alert.Due.Value.Ticks;
            string heading="到点 · "+alert.Title;
            alertTitle.Text=heading; tips.SetToolTip(alertTitle,heading);
            tray.Text="ReTime · "+due.Count+" 项到点";
            rail.AccessibleName="展开 ReTime，"+due.Count+" 项到点";
            if(!Visible) return;
            if(lastAlert!=currentKey)
            {
                lastAlert=currentKey; rail.Invalidate();
                if (prefs.Folded || !ContainsFocus || WindowState==FormWindowState.Minimized)
                {
                    string body=alert.Title.Length>200 ? alert.Title.Substring(0,200) : alert.Title;
                    balloonItem=alert.Id;
                    tray.ShowBalloonTip(8000,"ReTime · 到点提醒",body,ToolTipIcon.Info);
                }
            }
            bool covered=prefs.Folded || ShouldStayBottom || WindowState==FormWindowState.Minimized || (!ContainsFocus && !TopMost);
            if(covered && !dialogOpen)
                dueWindow.Present(alert,Screen.FromControl(this).WorkingArea,prefs.Side=="left");
            else dueWindow.Hide();
        }
        protected override bool ProcessCmdKey(ref Message msg,Keys data)
        {
            if(data==(Keys.Control|Keys.N)) { RevealBoard(); entry.Focus(); return true; }
            if(data==(Keys.Control|Keys.Z) && !(entry.Focused && entry.CanUndo)) { Undo(); return true; }
            if(data==Keys.Delete && list.Focused && list.SelectedItem is ReminderItem)
            { var r=(ReminderItem)list.SelectedItem; Alter(()=>store.Remove(r.Id),"已删除，可撤销"); return true; }
            if((data==Keys.Apps || data==(Keys.Shift|Keys.F10)) && list.Focused && list.SelectedIndex>=0)
            { var rect=list.GetItemRectangle(list.SelectedIndex); ShowItemMenu((ReminderItem)list.SelectedItem,new Point(rect.Right/2,rect.Top+rect.Height/2)); return true; }
            return base.ProcessCmdKey(ref msg,data);
        }
        protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); ControlPaint.DrawBorder(e.Graphics,ClientRectangle,Paper.Line,ButtonBorderStyle.Solid); }
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if(ready)
            {
                SavePreferences();
                if(prefsDirty && e.CloseReason==CloseReason.UserClosing && MessageBox.Show(this,"偏好和输入草稿未能保存。仍要退出吗？","ReTime",MessageBoxButtons.YesNo,MessageBoxIcon.Warning)!=DialogResult.Yes)
                    e.Cancel=true;
            }
            base.OnFormClosing(e);
        }
        protected override void Dispose(bool disposing)
        {
            if(disposing && !closed)
            {
                closed=true;
                SystemEvents.DisplaySettingsChanged-=DisplayChanged;
                clock.Dispose(); saveDelay.Dispose(); tips.Dispose();
                tray.Visible=false; tray.Dispose(); trayMenu.Dispose();
                if(dueWindow!=null) dueWindow.Dispose();
                if(brandIcon.Image!=null) brandIcon.Image.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
