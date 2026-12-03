using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using static ReTime.UiLanguage;

namespace ReTime
{
    internal static class Paper
    {
        internal static readonly Color Surface = Color.FromArgb(247, 247, 247);
        internal static readonly Color Ink = Color.FromArgb(34, 34, 34);
        internal static readonly Color Muted = Color.FromArgb(85, 85, 85);
        internal static readonly Color Line = Color.FromArgb(214, 214, 214);
        internal static readonly Color Hover = Color.FromArgb(233, 233, 233);
        private static readonly string TextFamily = InstalledTextFamily();
        internal static readonly Font Body = new Font(TextFamily, 11.25f);
        internal static readonly Font Emphasis = new Font(TextFamily, 11.25f, FontStyle.Bold);
        internal static readonly Font Small = new Font(TextFamily, 10.5f);
        internal static readonly Font Row = new Font(TextFamily, 14f);
        internal static readonly Font RowEmphasis = new Font(TextFamily, 14f, FontStyle.Bold);
        internal static readonly Font Time = new Font("Segoe UI", 18.5f);
        internal static readonly Font NextTime = new Font("Segoe UI", 18.5f, FontStyle.Bold);
        internal static readonly Font Brand = new Font("Segoe UI", 16f, FontStyle.Bold);

        private static string InstalledTextFamily()
        {
            const string preferred = "Microsoft YaHei UI";
            using (var font = new Font(preferred, 11.25f))
                return font.Name == preferred ? preferred : "Segoe UI";
        }

        internal static GraphicsPath Rounded(RectangleF bounds, float radius)
        {
            var path = new GraphicsPath();
            float d = Math.Min(radius * 2, Math.Min(bounds.Width, bounds.Height));
            if (d <= 1)
                path.AddRectangle(bounds);
            else
            {
                path.AddArc(bounds.X, bounds.Y, d, d, 180, 90);
                path.AddArc(bounds.Right - d, bounds.Y, d, d, 270, 90);
                path.AddArc(bounds.Right - d, bounds.Bottom - d, d, d, 0, 90);
                path.AddArc(bounds.X, bounds.Bottom - d, d, d, 90, 90);
                path.CloseFigure();
            }
            return path;
        }

        internal static void DrawBell(Graphics g, RectangleF bounds, bool quiet, Color color)
        {
            var state = g.Save();
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TranslateTransform(bounds.X, bounds.Y);
            g.ScaleTransform(bounds.Width / 20, bounds.Height / 20);
            using (var p = new Pen(color, 1.55f) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
            using (var path = new GraphicsPath())
            {
                path.AddBezier(3, 14, 5, 12.2f, 5.5f, 11, 5.5f, 8);
                path.AddBezier(5.5f, 8, 5.5f, 1.5f, 14.5f, 1.5f, 14.5f, 8);
                path.AddBezier(14.5f, 8, 14.5f, 11, 15, 12.2f, 17, 14);
                path.CloseFigure();
                g.DrawPath(p, path);
                g.DrawArc(p, 8, 14.6f, 4, 2.5f, 8, 164);
                if (quiet) g.DrawLine(p, 2.5f, 2.5f, 17.5f, 17.5f);
            }
            g.Restore(state);
        }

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

    internal enum Mark { Compact, Expand, Settings, Top, Normal, Bottom, FoldLeft, FoldRight, Calendar, Enter, Layers, Close }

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

    internal sealed class ModeButton : Button
    {
        internal bool Quiet { get; set; }
        internal ModeButton()
        {
            Name = "captureMode";
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            Cursor = Cursors.Hand;
            BackColor = Paper.Surface;
            Font = Paper.Small;
            SetStyle(ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer, true);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(BackColor);
            float scale = DeviceDpi / 96f;
            if (ClientRectangle.Contains(PointToClient(MousePosition)))
            {
                using (var shape = Paper.Rounded(RectangleF.Inflate(ClientRectangle, -2 * scale, -3 * scale), 7 * scale))
                using (var brush = new SolidBrush(Paper.Hover)) g.FillPath(brush, shape);
            }
            string label = Quiet ? T("安静", "Quiet") : T("提醒", "Remind");
            const TextFormatFlags flags = TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.VerticalCenter;
            int labelWidth = TextRenderer.MeasureText(g, label, Font, Size.Empty, flags).Width;
            float icon = 17 * scale, gap = 4 * scale;
            float left = (Width - icon - gap - labelWidth) / 2;
            Paper.DrawBell(g, new RectangleF(left, (Height - icon) / 2, icon, icon), Quiet, Paper.Muted);
            var textBounds = new Rectangle((int)Math.Ceiling(left + icon + gap), 0, labelWidth + 1, Height);
            TextRenderer.DrawText(g, label, Font, textBounds, Paper.Ink, flags);
            if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g, Rectangle.Inflate(ClientRectangle, -2, -2));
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
            g.Clear(BackColor);
            if (Enabled && hovered)
            {
                using (var shape = Paper.Rounded(RectangleF.Inflate(ClientRectangle, -2, -2), 6f * DeviceDpi / 96))
                using (var brush = new SolidBrush(Paper.Hover)) g.FillPath(brush, shape);
            }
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
                    case Mark.Close:
                        g.DrawLine(p, 5, 5, 15, 15);
                        g.DrawLine(p, 15, 5, 5, 15);
                        break;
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

        internal void ApplyDpi() { ItemHeight = Math.Max(1, Logical(72)); }

        private int Logical(int value) { return (int)Math.Round(value * DeviceDpi / 96.0); }

        protected override void OnDrawItem(DrawItemEventArgs e)
        {
            if (e.Index < 0 || e.Index >= Items.Count) return;
            var r = (ReminderItem)Items[e.Index];
            var g = e.Graphics;
            var bounds = e.Bounds;
            bool selected = Focused && (e.State & DrawItemState.Selected) != 0;
            using (var brush = new SolidBrush(selected ? Paper.Hover : Paper.Surface)) g.FillRectangle(brush, bounds);
            var stamp = Done ? r.CompletedAt : r.Due;
            bool first = !Done && e.Index == 0;
            const TextFormatFlags lineFlags = TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix |
                TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis;
            int titleStart = Logical(106);
            int inset = Logical(3);
            int metadataWidth = titleStart - inset - Logical(8);
            if (stamp.HasValue)
            {
                var now = DateTime.Now;
                string time = stamp.Value.ToString("HH:mm", System.Globalization.CultureInfo.InvariantCulture);
                string day = !Done && !r.IsQuiet && stamp.Value <= now ? T("已到点", "Due") : UiLanguage.Day(stamp.Value, now);
                TextRenderer.DrawText(g, time, first ? Paper.NextTime : Paper.Time,
                    new Rectangle(inset, bounds.Top + Logical(6), metadataWidth, Logical(34)), Done ? Paper.Muted : Paper.Ink, lineFlags);
                var dateBounds = new Rectangle(inset, bounds.Top + Logical(40), metadataWidth, Logical(22));
                if (!Done && r.IsQuiet)
                {
                    int bell = Logical(15);
                    Paper.DrawBell(g, new RectangleF(inset, dateBounds.Top + (dateBounds.Height - bell) / 2f, bell, bell), true, Paper.Muted);
                    dateBounds.X += bell + Logical(3);
                    dateBounds.Width -= bell + Logical(3);
                }
                TextRenderer.DrawText(g, day, Paper.Small, dateBounds, Paper.Muted, lineFlags);
            }
            else
            {
                TextRenderer.DrawText(g, T("未定时", "No time"), Paper.Body,
                    new Rectangle(inset, bounds.Top, metadataWidth, bounds.Height), Paper.Muted, lineFlags);
            }
            Font titleFont = first ? Paper.RowEmphasis : Paper.Row;
            int titleWidth = Math.Max(1, bounds.Width - titleStart - Logical(75));
            const TextFormatFlags wrap = TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix | TextFormatFlags.WordBreak;
            int titleHeight = TextRenderer.MeasureText(g, r.Title, titleFont, new Size(titleWidth, int.MaxValue), wrap).Height;
            titleHeight = Math.Min(bounds.Height - Logical(8), titleHeight);
            var titleBounds = new Rectangle(titleStart, bounds.Top + (bounds.Height - titleHeight) / 2, titleWidth, titleHeight);
            TextRenderer.DrawText(g, r.Title, titleFont, titleBounds, Done ? Paper.Muted : Paper.Ink, wrap | TextFormatFlags.EndEllipsis);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            int cx=bounds.Right-Logical(49), cy=bounds.Top+bounds.Height/2, rad=Logical(10);
            using (var pen=new Pen(Paper.Ink,Math.Max(1f,1.6f*DeviceDpi/96f)))
            {
                g.DrawEllipse(pen,cx-rad,cy-rad,2*rad,2*rad);
                if (Done) g.DrawLines(pen,new[] {new Point(cx-Logical(4),cy), new Point(cx-Logical(1),cy+Logical(3)),new Point(cx+Logical(4),cy-Logical(3))});
            }
            using (var brush=new SolidBrush(Paper.Muted))
            {
                for (int i=0;i<3;i++) g.FillEllipse(brush,bounds.Right-Logical(22-i*5),cy-Logical(2),Logical(3),Logical(3));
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
            if (e.Button == MouseButtons.Right || (e.Button==MouseButtons.Left && e.X>=ClientSize.Width-Logical(30)))
            { if (OnMore!=null) OnMore(item,e.Location); }
            else if (e.Button==MouseButtons.Left && e.X>=ClientSize.Width-Logical(69))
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
