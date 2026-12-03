using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using static ReTime.UiLanguage;

namespace ReTime
{
    internal static class Paper
    {
        internal static readonly Color Surface = Color.FromArgb(249, 249, 247);
        internal static readonly Color Ink = Color.FromArgb(28, 29, 31);
        internal static readonly Color Muted = Color.FromArgb(76, 77, 79);
        internal static readonly Color Line = Color.FromArgb(210, 210, 207);
        internal static readonly Color Hover = Color.FromArgb(232, 232, 229);
        internal static readonly Font Body = new Font("Microsoft YaHei UI", 9f);
        internal static readonly Font Small = new Font("Microsoft YaHei UI", 8.25f);
        internal static readonly Font Row = new Font("Microsoft YaHei UI", 10.5f);
        internal static readonly Font Time = new Font("Segoe UI", 13f, FontStyle.Bold);
        internal static readonly Font Brand = new Font("Segoe UI", 14f, FontStyle.Bold);

        internal static Button TextButton(string name, string text, EventHandler click)
        {
            var b = new Button { Name = name, Text = text, AccessibleName = text,
                Font = Body, FlatStyle = FlatStyle.Flat, BackColor = Surface, ForeColor = Ink,
                Cursor = Cursors.Hand, UseVisualStyleBackColor = false, Margin = Padding.Empty };
            b.FlatAppearance.BorderSize = 0;
            b.FlatAppearance.MouseOverBackColor = Hover;
            b.Click += click;
            return b;
        }
    }

    internal enum Mark { Compact, Expand, Settings, Top, Normal, Bottom, FoldLeft, FoldRight, Calendar, Enter, Layers }

    internal sealed class CaptureBox : TextBox
    {
        internal bool IsComposing { get; private set; }

        protected override void WndProc(ref Message message)
        {
            if (message.Msg == 0x010D) IsComposing = true; // WM_IME_STARTCOMPOSITION
            base.WndProc(ref message);
            if (message.Msg == 0x010E) IsComposing = false; // WM_IME_ENDCOMPOSITION
        }
    }

    internal sealed class MarkButton : Button
    {
        private bool hovered;
        private Mark mark;
        internal Mark Mark { get { return mark; } set { mark = value; Invalidate(); } }
        internal MarkButton(string name, string label, Mark mark, EventHandler click)
        {
            Name = name; AccessibleName = label; AccessibleRole = AccessibleRole.PushButton;
            this.mark = mark; Cursor = Cursors.Hand; FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0; UseVisualStyleBackColor = false; BackColor = Paper.Surface;
            SetStyle(ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer, true);
            Click += click;
        }
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovered = true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovered = false; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(Enabled && hovered ? Paper.Hover : BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float scale = Math.Min(Width / 29f, Height / 29f);
            var state = g.Save();
            g.TranslateTransform((Width - 20 * scale) / 2, (Height - 20 * scale) / 2);
            g.ScaleTransform(scale, scale);
            Color ink = Enabled ? Paper.Ink : Color.FromArgb(149, 149, 146);
            using (var p = new Pen(ink, 1.5f) { LineJoin = LineJoin.Round, StartCap = LineCap.Round, EndCap = LineCap.Round })
            using (var b = new SolidBrush(ink))
            {
                switch (mark)
                {
                    case Mark.Top: case Mark.Bottom: case Mark.Normal: case Mark.Layers:
                        for (int i = 2; i >= 0; i--)
                        {
                            float y = 2.5f + i * 3.8f;
                            var pts = new[] { new PointF(10, y), new PointF(17.4f, y + 3.7f), new PointF(10, y + 7.4f), new PointF(2.6f, y + 3.7f) };
                            bool filled = (mark == Mark.Top && i == 0) || (mark == Mark.Bottom && i == 2);
                            using (var face = new SolidBrush(filled ? ink : (hovered ? Paper.Hover : BackColor))) g.FillPolygon(face, pts);
                            g.DrawPolygon(p, pts);
                        }
                        break;
                    case Mark.FoldLeft: case Mark.FoldRight:
                        g.DrawRectangle(p, 2.5f, 4, 15, 12);
                        float side = mark == Mark.FoldLeft ? 6.5f : 13.5f;
                        g.DrawLine(p, side, 4, side, 16);
                        break;
                    case Mark.Settings:
                        for (int i = 0; i < 3; i++)
                        {
                            int y = 5 + i * 5, x = i == 1 ? 13 : 7;
                            g.DrawLine(p, 3, y, x - 2, y); g.DrawLine(p, x + 2, y, 17, y);
                            g.DrawEllipse(p, x - 2, y - 2, 4, 4);
                        }
                        break;
                    case Mark.Compact:
                        g.DrawLines(p, new[] { new Point(3,3), new Point(8,8), new Point(8,4) });
                        g.DrawLine(p, 8,8,4,8);
                        g.DrawLines(p, new[] { new Point(17,17), new Point(12,12), new Point(12,16) });
                        g.DrawLine(p,12,12,16,12);
                        break;
                    case Mark.Expand:
                        g.DrawLines(p, new[] { new Point(8,8), new Point(3,3), new Point(3,7) });
                        g.DrawLine(p,3,3,7,3);
                        g.DrawLines(p, new[] { new Point(12,12), new Point(17,17), new Point(17,13) });
                        g.DrawLine(p,17,17,13,17);
                        break;
                    case Mark.Calendar:
                        g.DrawRectangle(p,3,5,14,12); g.DrawLine(p,3,9,17,9);
                        g.DrawLine(p,6,3,6,6); g.DrawLine(p,14,3,14,6);
                        g.DrawLine(p,10,11,10,15); g.DrawLine(p,8,13,12,13);
                        break;
                    case Mark.Enter:
                        g.DrawLines(p,new[] { new Point(16,5), new Point(16,12), new Point(4,12), new Point(8,8) });
                        g.DrawLine(p,4,12,8,16);
                        break;
                }
            }
            g.Restore(state);
            if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g, Rectangle.Inflate(ClientRectangle,-2,-2));
        }
    }

    internal sealed class ReminderList : ListBox
    {
        internal bool Done { get; set; }
        internal event Action<ReminderItem> OnEdit;
        internal event Action<ReminderItem> OnToggle;
        internal event Action<ReminderItem, Point> OnMore;
        internal ReminderList()
        {
            Name = "reminderList";
            RefreshLanguage();
            DrawMode = DrawMode.OwnerDrawFixed; BorderStyle = BorderStyle.None;
            IntegralHeight = false; DisplayMember = "Title"; Font = Paper.Row;
            BackColor = Paper.Surface; ForeColor = Paper.Ink;
        }

        internal void RefreshLanguage()
        {
            AccessibleName = T("提醒清单", "Reminder list");
            AccessibleDescription = T("点名称编辑，点圆圈完成或恢复。选中事项后也可按回车编辑、空格完成。",
                "Click a title to edit, or its circle to complete or restore. For a selected task, press Enter to edit or Space to toggle completion.");
            Invalidate();
        }

        internal void ApplyDpi() { ItemHeight = Math.Max(1, Logical(61)); }

        private int Logical(int value) { return (int)Math.Round(value * DeviceDpi / 96.0); }

        protected override void OnDrawItem(DrawItemEventArgs e)
        {
            if (e.Index < 0 || e.Index >= Items.Count) return;
            var r = (ReminderItem)Items[e.Index];
            var g = e.Graphics;
            var bounds = e.Bounds;
            bool selected = Focused && (e.State & DrawItemState.Selected) != 0;
            using (var brush = new SolidBrush(selected ? Paper.Hover : Paper.Surface)) g.FillRectangle(brush, bounds);
            string time, date;
            var stamp = Done ? r.CompletedAt : r.Due;
            if (stamp.HasValue)
            {
                var now = DateTime.Now;
                time = stamp.Value.ToString("HH:mm", System.Globalization.CultureInfo.InvariantCulture);
                date = UiLanguage.Day(stamp.Value, now);
                if (!Done && !r.IsQuiet && stamp.Value <= now) date = T("已到点", "Due");
            }
            else { time = T("随时", "Any time"); date = T("未定时", "No time"); }
            int titleStart = IsEnglish ? 100 : 79;
            TextRenderer.DrawText(g,time,Paper.Time,new Rectangle(Logical(3),bounds.Top+Logical(7),Logical(titleStart-5),Logical(26)),Paper.Ink,
                TextFormatFlags.NoPadding|TextFormatFlags.SingleLine|TextFormatFlags.VerticalCenter);
            if (!Done && stamp.HasValue && r.IsQuiet)
                TextRenderer.DrawText(g,T("静","Quiet"),Paper.Small,new Rectangle(Logical(56),bounds.Top+Logical(7),Logical(titleStart-58),Logical(26)),Paper.Muted,
                    TextFormatFlags.NoPadding|TextFormatFlags.SingleLine|TextFormatFlags.VerticalCenter);
            TextRenderer.DrawText(g,date,Paper.Small,new Rectangle(Logical(3),bounds.Top+Logical(31),Logical(titleStart-5),Logical(19)),Paper.Muted,
                TextFormatFlags.NoPadding|TextFormatFlags.SingleLine);
            var titleBounds = new Rectangle(Logical(titleStart),bounds.Top+Logical(3),Math.Max(10,bounds.Width-Logical(titleStart+62)),bounds.Height-Logical(8));
            TextRenderer.DrawText(g,r.Title,Paper.Row,titleBounds,Done ? Paper.Muted : Paper.Ink,
                TextFormatFlags.NoPadding|TextFormatFlags.VerticalCenter|TextFormatFlags.WordBreak|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            int cx=bounds.Right-Logical(42), cy=bounds.Top+bounds.Height/2, rad=Logical(8);
            using (var pen=new Pen(Paper.Ink,Math.Max(1f,1.2f*DeviceDpi/96f)))
            {
                g.DrawEllipse(pen,cx-rad,cy-rad,2*rad,2*rad);
                if (Done) g.DrawLines(pen,new[] {new Point(cx-Logical(4),cy), new Point(cx-Logical(1),cy+Logical(3)),new Point(cx+Logical(4),cy-Logical(3))});
            }
            using (var brush=new SolidBrush(Paper.Muted))
            {
                for (int i=0;i<3;i++) g.FillEllipse(brush,bounds.Right-Logical(20-i*4),cy-Logical(1),Logical(2),Logical(2));
            }
            using (var line=new Pen(Paper.Line)) g.DrawLine(line,0,bounds.Bottom-1,bounds.Right,bounds.Bottom-1);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            int i=IndexFromPoint(e.Location);
            if (i<0 || i>=Items.Count || !GetItemRectangle(i).Contains(e.Location)) return;
            SelectedIndex=i;
            var item=(ReminderItem)Items[i];
            if (e.Button == MouseButtons.Right || (e.Button==MouseButtons.Left && e.X>=ClientSize.Width-Logical(26)))
            { if (OnMore!=null) OnMore(item,e.Location); }
            else if (e.Button==MouseButtons.Left && e.X>=ClientSize.Width-Logical(61))
            { if (OnToggle!=null) OnToggle(item); }
            else if (e.Button==MouseButtons.Left && OnEdit!=null) OnEdit(item);
        }
        protected override void OnKeyDown(KeyEventArgs e)
        {
            var item=SelectedItem as ReminderItem;
            if (item!=null && e.KeyCode==Keys.Space && OnToggle!=null) { e.SuppressKeyPress=true; OnToggle(item); return; }
            if (item!=null && e.KeyCode==Keys.Enter && OnEdit!=null) { e.SuppressKeyPress=true; OnEdit(item); return; }
            base.OnKeyDown(e);
        }
    }
}
