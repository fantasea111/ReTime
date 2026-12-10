using System;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;
using static ReTime.UiLanguage;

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
        private readonly Button rail, pending, completed, finish, later, dismiss, undo;
        private readonly ModeButton captureMode = new ModeButton();
        private const int BoardWidth = 468, FullHeight = 408, CompactHeight = 268;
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
        private DateTime? balloonDueUtc;
        private string lastAlert, feedback = "";
        private DateTime feedbackEnds, lastMinute;
        private Point? dragOrigin;
        private Point dragStart;

        public MainForm(ReTimeStore store)
        {
            this.store = store;
            prefs = store.Settings;
            UiLanguage.Use(prefs.Language);
            Name = "mainBoard";
            AutoScaleMode = AutoScaleMode.None; Font = Paper.Body; ForeColor = Paper.Ink;
            BackColor = Paper.Line; FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = true; KeyPreview = true; DoubleBuffered = true;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath) ?? SystemIcons.Application;
            MaximumSize = Size.Empty;
            board.BackColor = header.BackColor = Paper.Surface;
            brand.Name = "brandName"; brand.Text = "ReTime"; brand.Font = Paper.Brand;
            brand.AutoSize = true; brand.TextAlign = ContentAlignment.MiddleLeft;
            brandIcon.Image = Icon.ToBitmap(); brandIcon.SizeMode = PictureBoxSizeMode.Zoom;
            AttachDrag(header); AttachDrag(brand); AttachDrag(brandIcon);
            pending = Paper.TextButton("pendingTab",T("待办", "To do"),(s,e)=>SwitchTab(false));
            completed = Paper.TextButton("completedTab",T("已完成", "Done"),(s,e)=>SwitchTab(true));
            foldButton = new MarkButton("foldButton",T("收起到屏幕边缘", "Fold to screen edge"),Mark.FoldRight,(s,e)=>FoldBoard());
            layerButton = new MarkButton("placementButton",T("窗口层级", "Window level"),Mark.Top,(s,e)=>ChangePlacement(prefs.Placement=="bottom" ? "top" : "bottom"));
            compactButton = new MarkButton("compactButton",T("紧凑模式", "Compact view"),Mark.Compact,(s,e)=>{ prefs.Compact=!prefs.Compact; ApplyGeometry(); MarkPreferences(); });
            settingsButton = new MarkButton("settingsButton",T("桌面设置", "Desktop settings"),Mark.Settings,(s,e)=>OpenSettings());
            header.Controls.AddRange(new Control[]{brandIcon,brand,pending,completed,compactButton,settingsButton,layerButton,foldButton});
            header.Paint+=(s,e)=>PaintHeader(e.Graphics);
            alertBar.BackColor=Paper.Hover;
            alertTitle.Name="alertTitle"; alertTitle.Font=Paper.Body; alertTitle.UseMnemonic=false; alertTitle.AutoEllipsis=true;
            alertTitle.TextAlign=ContentAlignment.MiddleLeft; alertTitle.Cursor=Cursors.Hand;
            alertTitle.Click+=(s,e)=> { if(alert!=null) EditItem(alert); };
            finish=Paper.TextButton("alertComplete",T("完成", "Done"),(s,e)=>{ if(alert!=null) Alter(()=>store.Toggle(alert.Id),T("已完成", "Done")); });
            later=Paper.TextButton("alertSnooze",T("稍后 10 分钟", "Snooze 10m"),(s,e)=>{ if(alert!=null) Alter(()=>store.Snooze(alert.Id,10),T("已延后 10 分钟", "Snoozed for 10 minutes")); });
            dismiss=Paper.TextButton("alertDismiss",T("知道了", "Dismiss"),(s,e)=>{ if(alert!=null) Alter(()=>store.Acknowledge(alert.Id),T("已收起提醒", "Reminder dismissed")); });
            finish.BackColor=later.BackColor=dismiss.BackColor=Paper.Hover; finish.Font=later.Font=dismiss.Font=Paper.Small;
            alertBar.Controls.AddRange(new Control[]{alertTitle,finish,later,dismiss});
            list.OnEdit+=EditItem;
            list.OnMore+=ShowItemMenu;
            list.OnToggle+=item=>Alter(()=>store.Toggle(item.Id),item.CompletedAt.HasValue ? T("已恢复到待办", "Moved back to To do") : T("已完成", "Done"));
            empty.Name="emptyMessage"; empty.Font=Paper.Row; empty.ForeColor=Paper.Muted; empty.TextAlign=ContentAlignment.MiddleCenter;
            hint.Name="capturePreview"; hint.Font=Paper.Small; hint.ForeColor=Paper.Muted; hint.AutoEllipsis=true;
            hint.TextAlign=ContentAlignment.MiddleLeft;
            undo=Paper.TextButton("undoButton",T("撤销", "Undo"),(s,e)=>Undo());
            captureMode.Click+=(s,e)=>
            {
                SetCaptureMode(!prefs.QuietByDefault);
                entry.Focus();
            };
            undo.Font=Paper.Small;
            calendarButton=new MarkButton("scheduleButton",T("选择事项日期与时间", "Choose task date and time"),Mark.Calendar,(s,e)=>EditItem(null));
            enterButton=new MarkButton("addButton",T("添加事项", "Add task"),Mark.Enter,(s,e)=>Submit());
            entry.Name="captureInput";
            entry.Font=Paper.Row; entry.BorderStyle=BorderStyle.None; entry.BackColor=Paper.Surface; entry.ForeColor=Paper.Ink;
            entry.Text=prefs.Draft ?? "";
            entry.TextChanged+=(s,e)=>{ prefs.Draft=entry.Text; feedback=""; MarkPreferences(); UpdateHint(); };
            entry.KeyDown+=(s,e)=>{ if(e.KeyCode==Keys.Enter && !entry.IsComposing && !e.Control && !e.Alt)
                { e.SuppressKeyPress=true; Submit(); } };
            entry.HandleCreated+=(s,e)=>RefreshCue();
            entry.GotFocus+=(s,e)=>board.Invalidate();
            entry.LostFocus+=(s,e)=>board.Invalidate();
            board.Paint+=(s,e)=>
            {
                int bottom = enterButton.Bottom + P(1);
                using (var pen = new Pen(entry.Focused ? Paper.Ink : Paper.Line, entry.Focused ? P(2) : 1))
                    e.Graphics.DrawLine(pen, P(18), bottom, board.Width - P(18), bottom);
            };
            board.Controls.AddRange(new Control[]{header,alertBar,list,empty,captureMode,hint,undo,calendarButton,entry,enterButton});
            rail=Paper.TextButton("edgeRail","ReTime",(s,e)=>RevealBoard()); rail.Font=Paper.Small;
            rail.Paint+=DrawRail;
            Controls.AddRange(new Control[]{board,rail});
            dueWindow=new DueWindow(Icon);
            dueWindow.Complete+=id=>Alter(()=>store.Toggle(id),T("已完成", "Done"));
            dueWindow.Snooze+=id=>Alter(()=>store.Snooze(id,10),T("已延后 10 分钟", "Snoozed for 10 minutes"));
            dueWindow.Dismiss+=id=>Alter(()=>store.Acknowledge(id),T("已收起提醒", "Reminder dismissed"));
            dueWindow.Open+=id=> { var item=store.Pending.FirstOrDefault(x=>x.Id==id); if(item!=null) { RevealBoard(); EditItem(item); } };
            trayMenu.Font=Paper.Body; trayMenu.ShowImageMargin=false;
            trayMenu.Items.Add("",null,(s,e)=>RevealBoard());
            trayMenu.Items.Add("",null,(s,e)=>{ RevealBoard(); entry.Focus(); });
            trayMenu.Items.Add("",null,(s,e)=>{ ChangePlacement("top"); RevealBoard(); });
            trayMenu.Items.Add("",null,(s,e)=>FoldBoard());
            trayMenu.Items.Add(new ToolStripSeparator());
            trayMenu.Items.Add("",null,(s,e)=>Close());
            tray.Icon=Icon; tray.ContextMenuStrip=trayMenu; tray.Visible=true;
            tray.MouseClick+=(s,e)=>{ if(e.Button==MouseButtons.Left) RevealBoard(); };
            tray.BalloonTipClicked+=(s,e)=>
            {
                if (!store.Due(DateTime.Now).Any(item=>item.Id==balloonItem && item.Due.Value.ToUniversalTime()==balloonDueUtc)) return;
                RevealBoard();
                SwitchTab(false);
                for (int i=0; i<list.Items.Count; i++)
                    if (((ReminderItem)list.Items[i]).Id == balloonItem) { list.SelectedIndex=i; break; }
            };
            saveDelay.Tick+=(s,e)=>{ saveDelay.Stop(); SavePreferences(); };
            clock.Tick+=(s,e)=>TickClock();
            ready=true; ApplyLanguage(prefs.Language); ApplyGeometry();
            SystemEvents.DisplaySettingsChanged+=DisplayChanged;
        }

        private void RefreshCue()
        {
            if(entry.IsHandleCreated) SetCue(entry.Handle,0x1501,new IntPtr(1),T("记一件事，可带时间", "Add an item or a time"));
        }

        private void ToolLabel(Control control,string label)
        {
            control.AccessibleName=label;
            tips.SetToolTip(control,label);
        }

        private void ApplyLanguage(string language)
        {
            UiLanguage.Use(language);
            feedback="";
            Text=T("ReTime · 桌面提醒","ReTime · Desktop reminders");
            AccessibleName=Text;
            ToolLabel(settingsButton,T("桌面设置","Desktop settings"));
            ToolLabel(foldButton,T("收起到屏幕边缘","Fold to screen edge"));
            ToolLabel(calendarButton,T("选择日期与时间","Choose a date and time"));
            ToolLabel(enterButton,T("添加事项（回车）","Add task (Enter)"));
            string dragHelp=T("拖动窗口，双击收起","Drag to move. Double-click to fold.");
            foreach(Control control in new Control[]{header,brand,brandIcon}) tips.SetToolTip(control,dragHelp);

            finish.AccessibleName=finish.Text=T("完成","Done");
            later.AccessibleName=later.Text=T("稍后 10 分钟","Snooze 10m");
            dismiss.AccessibleName=dismiss.Text=T("知道了","Dismiss");
            undo.AccessibleName=undo.Text=T("撤销","Undo");
            tips.SetToolTip(undo,T("撤销上一次事项操作  Ctrl+Z","Undo the last task change (Ctrl+Z)"));
            entry.AccessibleName=T("时间和事项","Task and time");
            entry.AccessibleDescription=T("例如明天九点开会。按回车保存。","For example, meeting tomorrow at 9 am. Press Enter to save.");
            RefreshCue();
            list.RefreshLanguage();
            dueWindow.RefreshLanguage();
            trayMenu.Items[0].Text=T("展开提醒清单","Show reminders");
            trayMenu.Items[1].Text=T("快速记一件","Quick entry");
            trayMenu.Items[2].Text=T("将清单置顶","Keep on top");
            trayMenu.Items[3].Text=foldButton.AccessibleName;
            trayMenu.Items[5].Text=T("退出 ReTime","Quit ReTime");
            RefreshTools();
            UpdateList();
        }

        private int P(int value) { return (int)Math.Round(value*DeviceDpi/96.0); }
        private void BoundsOf(Control c,int x,int y,int w,int h) { c.SetBounds(P(x),P(y),Math.Max(1,P(w)),Math.Max(1,P(h))); }

        private void Arrange()
        {
            if(!ready || positioning) return;
            if(prefs.Folded) return;
            int inner = (int)Math.Round(board.ClientSize.Width * 96.0 / DeviceDpi);
            int h = (int)Math.Round(board.ClientSize.Height * 96.0 / DeviceDpi);
            int headerHeight = prefs.Compact ? 50 : 56;
            int sideInset = inner < 400 ? 10 : 16;
            int toolWidth = inner < 400 ? 30 : 34;
            int toolsStart = inner - sideInset - 4 * toolWidth;
            BoundsOf(header, 0, 0, inner, headerHeight);
            BoundsOf(brandIcon, sideInset - 4, (headerHeight - 34) / 2, 34, 34);
            brand.Visible = inner >= 400;
            brand.Location = new Point(brandIcon.Right, (header.Height - brand.Height) / 2);
            int brandEnd = brand.Visible ? brand.Right : brandIcon.Right;
            int firstTab = (int)Math.Ceiling(brandEnd * 96.0 / DeviceDpi) + 8;
            int tabWidth = Math.Min(87, (toolsStart - firstTab - 6) / 2);
            BoundsOf(pending, firstTab, 5, tabWidth, headerHeight - 15);
            BoundsOf(completed, firstTab + tabWidth + 2, 5, tabWidth, headerHeight - 15);
            BoundsOf(compactButton, toolsStart, (headerHeight - 34) / 2, toolWidth, 34);
            BoundsOf(settingsButton, toolsStart + toolWidth, (headerHeight - 34) / 2, toolWidth, 34);
            BoundsOf(layerButton, toolsStart + 2 * toolWidth, (headerHeight - 34) / 2, toolWidth, 34);
            BoundsOf(foldButton, toolsStart + 3 * toolWidth, (headerHeight - 34) / 2, toolWidth, 34);

            bool alertVisible = alert != null;
            bool stackAlert = inner < 400;
            int alertHeight = alertVisible ? (stackAlert ? 68 : 48) : 0;
            alertBar.Visible = alertVisible;
            int alertWidth = inner - 2 * sideInset;
            BoundsOf(alertBar, sideInset, headerHeight + 2, alertWidth, alertHeight);
            int actionStart = stackAlert ? 2 : alertWidth - 201;
            int actionTop = stackAlert ? 30 : 3;
            int actionHeight = stackAlert ? 34 : 42;
            BoundsOf(alertTitle, 8, 2, stackAlert ? alertWidth - 16 : actionStart - 12, stackAlert ? 28 : 44);
            BoundsOf(finish, actionStart, actionTop, 48, actionHeight);
            BoundsOf(later, actionStart + 48, actionTop, 86, actionHeight);
            BoundsOf(dismiss, actionStart + 134, actionTop, 65, actionHeight);

            int footer = h - 88;
            int listTop = headerHeight + alertHeight + 2;
            BoundsOf(list, sideInset, listTop, inner - 2 * sideInset, Math.Max(1, footer - listTop));
            empty.Bounds = list.Bounds;
            BoundsOf(hint, sideInset + 3, footer + 3, inner - 2 * sideInset - 66, 24);
            BoundsOf(undo, inner - sideInset - 58, footer + 2, 58, 27);
            int inputY = h - 57;
            int modeWidth = IsEnglish ? 86 : 68;
            int enterLeft = inner - sideInset - 36;
            int modeLeft = enterLeft - modeWidth - 2;
            BoundsOf(calendarButton, sideInset - 2, inputY, 34, 39);
            BoundsOf(entry, sideInset + 38, inputY, modeLeft - sideInset - 43, 36);
            entry.Top = calendarButton.Top + (calendarButton.Height - entry.Height) / 2;
            BoundsOf(captureMode, modeLeft, inputY, modeWidth, 39);
            BoundsOf(enterButton, enterLeft, inputY, 36, 39);
            header.Invalidate(); board.Invalidate(); list.ApplyDpi();
        }

        private void PaintHeader(Graphics g)
        {
            using(var rule=new Pen(Paper.Line)) g.DrawLine(rule,P(16),header.Height-1,header.Width-P(16),header.Height-1);
            var active=showDone ? completed : pending;
            using(var rule=new Pen(Paper.Ink,Math.Max(2,P(2)))) g.DrawLine(rule,active.Left+P(6),header.Height-P(5),active.Right-P(6),header.Height-P(5));
        }

        private void DrawRail(object sender,PaintEventArgs e)
        {
            var g=e.Graphics; g.Clear(Paper.Surface);
            if(brandIcon.Image!=null) g.DrawImage(brandIcon.Image,new Rectangle((rail.Width-P(17))/2,P(7),P(17),P(17)));
            string text=alert==null ? "ReTime" : T("到点", "Due");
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
        }

        private void ApplyGeometry()
        {
            if(!ready) return;
            positioning=true;
            var screen=dragOrigin.HasValue ? Screen.FromPoint(Cursor.Position) : prefs.X.HasValue && prefs.Y.HasValue
                ? Screen.FromPoint(new Point(prefs.X.Value+P(45),prefs.Y.Value+P(25))) : Screen.PrimaryScreen;
            var a=screen.WorkingArea;
            var size=new Size(Math.Min(a.Width,P(prefs.Folded ? 34 : BoardWidth)),Math.Min(a.Height,P(prefs.Folded ? 108 : prefs.Compact ? CompactHeight : FullHeight)));
            int x=dragOrigin.HasValue ? Left : prefs.X ?? a.Right-P(BoardWidth + 24);
            int y=dragOrigin.HasValue ? Top : prefs.Y ?? a.Top+P(28);
            if(prefs.Folded) { x=prefs.Side=="left" ? a.Left : a.Right-size.Width; y+=(P(prefs.Compact ? CompactHeight : FullHeight)-size.Height)/2; }
            x=Math.Max(a.Left,Math.Min(x,a.Right-size.Width)); y=Math.Max(a.Top,Math.Min(y,a.Bottom-size.Height));
            SetBounds(x,y,size.Width,size.Height);
            FitSurface();
            rail.Visible=prefs.Folded; board.Visible=!prefs.Folded;
            if(prefs.Folded) rail.BringToFront();
            Opacity=Math.Max(50,Math.Min(100,prefs.Opacity))/100.0;
            positioning=false;
            Arrange(); ApplyLayer(); RefreshTools();
        }
        private void FitSurface()
        {
            WindowSurface.Apply(this, prefs.Folded ? (Control)rail : board);
        }
        protected override void OnClientSizeChanged(EventArgs e)
        {
            base.OnClientSizeChanged(e);
            if (!ready || positioning || WindowState == FormWindowState.Minimized) return;
            FitSurface();
            Arrange();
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
            string layer=prefs.Placement=="top" ? T("置顶", "top") : prefs.Placement=="bottom" ? T("置底", "bottom") : T("普通", "normal");
            string next=prefs.Placement=="bottom" ? T("置顶", "top") : T("置底", "bottom");
            layerButton.Mark=prefs.Placement=="top" ? Mark.Top : prefs.Placement=="bottom" ? Mark.Bottom : Mark.Normal;
            layerButton.AccessibleName=string.Format(T("窗口层级，当前{0}，点击{1}", "Window level: {0}. Switch to {1}."),layer,next); tips.SetToolTip(layerButton,layerButton.AccessibleName);
            compactButton.Mark=prefs.Compact ? Mark.Expand : Mark.Compact;
            compactButton.AccessibleName=prefs.Compact ? T("展开完整清单", "Expand full list") : T("切换为紧凑悬浮", "Switch to compact view");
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

        private void SwitchTab(bool done)
        {
            bool changed=showDone!=done;
            showDone=done;
            UpdateList(changed);
        }
        private void UpdateList(bool resetPosition=false)
        {
            var p=store.Pending; var c=store.Completed;
            pending.Text=T("待办", "To do")+" "+CountText(p.Count); completed.Text=T("已完成", "Done")+" "+CountText(c.Count);
            pending.AccessibleName=pending.Text; completed.AccessibleName=completed.Text;
            pending.Font=showDone ? Paper.Body : Paper.Emphasis;
            completed.Font=showDone ? Paper.Emphasis : Paper.Body;
            pending.ForeColor=showDone ? Paper.Muted : Paper.Ink;
            completed.ForeColor=showDone ? Paper.Ink : Paper.Muted;
            list.Done=showDone;
            var current=resetPosition ? null : list.SelectedItem as ReminderItem;
            int previousIndex=list.SelectedIndex;
            int top=!resetPosition && list.Items.Count>0 ? list.TopIndex : 0;
            bool continueInList=!resetPosition && list.Focused && previousIndex>=0;
            list.BeginUpdate();
            try
            {
                list.Items.Clear();
                foreach(var item in showDone ? c : p) list.Items.Add(item);
                if(current!=null) for(int i=0;i<list.Items.Count;i++) if(((ReminderItem)list.Items[i]).Id==current.Id) { list.SelectedIndex=i; break; }
                if(continueInList && list.SelectedIndex<0 && list.Items.Count>0)
                    list.SelectedIndex=Math.Min(previousIndex,list.Items.Count-1);
                if(list.Items.Count>0) list.TopIndex=Math.Max(0,Math.Min(top,list.Items.Count-1));
            }
            finally { list.EndUpdate(); }
            empty.Text=showDone ? T("完成的事项会出现在这里", "Completed tasks appear here") : T("清单已清空", "No tasks to do");
            empty.Visible=list.Items.Count==0; list.Visible=list.Items.Count!=0;
            if(continueInList && list.Items.Count==0) entry.Focus();
            undo.Visible=store.CanUndo;
            Arrange(); UpdateAlerts(); UpdateHint();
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
            captureMode.Text=prefs.QuietByDefault ? T("安静模式", "Quiet") : T("提醒模式", "Remind");
            captureMode.Quiet=prefs.QuietByDefault; captureMode.Invalidate();
            captureMode.AccessibleName=captureMode.Text;
            string modeHelp=prefs.QuietByDefault ? T("保留事项时间，到点不提醒。点击切换为提醒模式。", "Keep the time without an alert. Click to switch to Remind.") : T("识别事项时间，到点提醒。点击切换为安静模式。", "Alert me when due. Click to switch to Quiet.");
            captureMode.AccessibleDescription=modeHelp; tips.SetToolTip(captureMode,modeHelp);
            hint.Text=feedback.Length>0 && DateTime.Now<feedbackEnds ? feedback : !hasText ? "" :
                !string.IsNullOrEmpty(result.Error) ? UiLanguage.ParseError(result.Error) : result.Due.HasValue ?
                UiLanguage.Stamp(result.Due.Value,DateTime.Now)+(prefs.QuietByDefault ? T(" · 不提醒", " · No alert") : T(" · 到点提醒", " · Alert")) : T("仅记录，不设提醒", "No time set");
            tips.SetToolTip(hint,hint.Text);
            enterButton.Enabled=hasText && string.IsNullOrEmpty(result.Error) && !string.IsNullOrWhiteSpace(result.Title);
        }
        private void Submit()
        {
            var r=Agenda.Parse(entry.Text,DateTime.Now);
            if(!string.IsNullOrEmpty(r.Error) || string.IsNullOrWhiteSpace(r.Title)) { UpdateHint(); return; }
            if(Alter(()=>store.Add(r.Title,r.Due,prefs.QuietByDefault),T("已添加", "Task added")))
            {
                entry.Clear(); prefs.Draft=""; SavePreferences(); showDone=false; UpdateList(); Feedback(T("已添加", "Task added")); entry.Focus();
            }
        }
        private void EditItem(ReminderItem item)
        {
            if(dialogOpen) return;
            var parsed=Agenda.Parse(entry.Text,DateTime.Now);
            using(var dlg=new EditReminderDialog(item==null ? parsed.Title : item.Title,
                item==null ? parsed.Due : item.Due,
                item==null,item==null ? prefs.QuietByDefault : item.IsQuiet))
            {
                if(ShowDeskDialog(dlg)!=DialogResult.OK) return;
                if(item!=null) Alter(()=>store.Edit(item.Id,dlg.ReminderTitle,dlg.DueTime,dlg.IsQuiet),T("已保存", "Saved"));
                else if(Alter(()=>store.Add(dlg.ReminderTitle,dlg.DueTime,dlg.IsQuiet),T("已添加", "Task added")))
                { entry.Clear(); SetCaptureMode(dlg.IsQuiet); SavePreferences(); showDone=false; UpdateList(); Feedback(T("已添加", "Task added")); }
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
                dlg.LanguageChanged+=ApplyLanguage;
                dlg.OpacityPreview+=value=>Opacity=value/100.0;
                if(ShowDeskDialog(dlg)!=DialogResult.OK)
                {
                    Opacity=prefs.Opacity/100.0;
                    ApplyLanguage(prefs.Language);
                    return;
                }
                dlg.ApplyTo(prefs); temporaryFront=false; ApplyGeometry(); MarkPreferences(); SavePreferences(); UpdateAlerts();
            }
        }
        private void ShowItemMenu(ReminderItem item,Point at)
        {
            var menu=new ContextMenuStrip { Font=Paper.Body, ShowImageMargin=false };
            menu.Items.Add(T("编辑事项", "Edit task"),null,(s,e)=>EditItem(item));
            menu.Items.Add(item.CompletedAt.HasValue ? T("恢复到待办", "Move back to To do") : T("标为完成", "Mark done"),null,(s,e)=>Alter(()=>store.Toggle(item.Id),T("已更新", "Updated")));
            if(!item.CompletedAt.HasValue && !item.IsQuiet) menu.Items.Add(T("稍后 10 分钟", "Snooze 10m"),null,(s,e)=>Alter(()=>store.Snooze(item.Id,10),T("已延后 10 分钟", "Snoozed for 10 minutes")));
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(T("删除事项", "Delete task"),null,(s,e)=>Alter(()=>store.Remove(item.Id),T("已删除，可撤销", "Task deleted. Undo available.")));
            menu.Closed+=(s,e)=>BeginInvoke(new Action(menu.Dispose));
            menu.Show(list,at);
        }
        private bool Alter(Action action,string message)
        {
            try { action(); UpdateList(); Feedback(message); return true; }
            catch(Exception ex) { ShowError(ex); return false; }
        }
        private void Undo() { if(store.CanUndo) Alter(()=>store.Undo(),T("已撤销", "Undone")); }
        private void Feedback(string value) { feedback=value; feedbackEnds=DateTime.Now.AddSeconds(4); UpdateHint(); }
        private void ShowError(Exception ex)
        {
            MessageBox.Show(this,T("无法保存这次更改。\r\n", "Could not save this change.\r\n")+ex.Message,"ReTime",MessageBoxButtons.OK,MessageBoxIcon.Warning);
        }
        private void MarkPreferences() { if(!ready) return; prefsDirty=true; saveDelay.Stop(); saveDelay.Start(); }
        private bool SavePreferences()
        {
            if(!prefsDirty) return true;
            try { store.SaveSettings(prefs); prefsDirty=false; return true; }
            catch(Exception ex) { Feedback(T("偏好设置保存失败", "Could not save settings")); tips.SetToolTip(hint,ex.Message); return false; }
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
                rail.AccessibleName=T("展开 ReTime 提醒清单", "Show ReTime reminders");
                if(tray.Text!=T("ReTime · 桌面提醒", "ReTime · Desktop reminders")) tray.Text=T("ReTime · 桌面提醒", "ReTime · Desktop reminders"); return;
            }
            DateTime dueInstant=alert.Due.Value.ToUniversalTime();
            string currentKey=alert.Id.ToString("N")+"@"+dueInstant.Ticks;
            string heading=T("到点 · ", "Due · ")+alert.Title;
            alertTitle.Text=heading; tips.SetToolTip(alertTitle,heading);
            tray.Text=string.Format(T("ReTime · {0} 项到点", "ReTime · {0} due"),due.Count);
            rail.AccessibleName=string.Format(T("展开 ReTime，{0} 项到点", "Open ReTime, {0} due"),due.Count);
            if(!Visible) return;
            if(lastAlert!=currentKey)
            {
                lastAlert=currentKey; rail.Invalidate();
                if (prefs.Folded || !ContainsFocus || WindowState==FormWindowState.Minimized)
                {
                    string body=alert.Title.Length>200 ? alert.Title.Substring(0,200) : alert.Title;
                    balloonItem=alert.Id; balloonDueUtc=dueInstant;
                    tray.ShowBalloonTip(8000,T("ReTime · 到点提醒", "ReTime · Reminder"),body,ToolTipIcon.Info);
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
            { var r=(ReminderItem)list.SelectedItem; Alter(()=>store.Remove(r.Id),T("已删除，可撤销", "Task deleted. Undo available.")); return true; }
            if((data==Keys.Apps || data==(Keys.Shift|Keys.F10)) && list.Focused && list.SelectedIndex>=0)
            { var rect=list.GetItemRectangle(list.SelectedIndex); ShowItemMenu((ReminderItem)list.SelectedItem,new Point(rect.Right/2,rect.Top+rect.Height/2)); return true; }
            return base.ProcessCmdKey(ref msg,data);
        }
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if(ready)
            {
                SavePreferences();
                if(prefsDirty && e.CloseReason==CloseReason.UserClosing && MessageBox.Show(this,T("偏好和输入草稿未能保存。仍要退出吗？", "Your settings and draft could not be saved. Quit anyway?"),"ReTime",MessageBoxButtons.YesNo,MessageBoxIcon.Warning)!=DialogResult.Yes)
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
