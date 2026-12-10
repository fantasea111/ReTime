using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace ReTime
{
    internal sealed class OpacitySlider : TrackBar
    {
        public OpacitySlider()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
                     ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct NativeRect { public int Left, Top, Right, Bottom; }

        [DllImport("user32.dll")]
        private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr wParam, out NativeRect rect);

        protected override void OnValueChanged(EventArgs e)
        {
            base.OnValueChanged(e);
            Invalidate();
        }

        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            // Read the thumb position from the native control so pointer hit-testing,
            // keyboard increments and accessibility use exactly the displayed value.
            const int getThumbRect = 0x0400 + 25;
            SendMessage(Handle, getThumbRect, IntPtr.Zero, out NativeRect thumb);
            float scale = DeviceDpi / 96f;
            float x = (thumb.Left + thumb.Right) / 2f, middle = (thumb.Top + thumb.Bottom) / 2f;
            float radius = 7.5f * scale;
            float start = Math.Min(radius + scale, Width / 2f), end = Width - start;
            x = Math.Max(start, Math.Min(end, x));
            var g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            bool contrast = SystemInformation.HighContrast;
            Color ink = contrast ? SystemColors.WindowText : Paper.Ink;
            Color track = contrast ? SystemColors.GrayText : Paper.Line;
            using (var basePen = new Pen(track, 3.5f * scale) { StartCap = LineCap.Round, EndCap = LineCap.Round })
            using (var fillPen = new Pen(ink, basePen.Width) { StartCap = LineCap.Round, EndCap = LineCap.Round })
            using (var fill = new SolidBrush(contrast ? SystemColors.Window : Color.White))
            using (var rim = new Pen(ink, 1.4f * scale))
            {
                g.DrawLine(basePen, start, middle, end, middle);
                if (x > start) g.DrawLine(fillPen, start, middle, x, middle);
                var knob = new RectangleF(x - radius, middle - radius, 2 * radius, 2 * radius);
                g.FillEllipse(fill, knob);
                g.DrawEllipse(rim, knob);
            }
            if (Focused && ShowFocusCues)
                ControlPaint.DrawFocusRectangle(g, Rectangle.Inflate(ClientRectangle, -1, -1), ink, BackColor);
        }
    }

    // Each segment remains a native radio button so arrow keys, Tab and screen readers
    // work the same way as in a standard Windows option group.
    internal sealed class SegmentedChoice : Panel
    {
        private readonly Option[] options;
        internal event EventHandler SelectionChanged;

        internal SegmentedChoice(string name, int count)
        {
            Name = name;
            AccessibleRole = AccessibleRole.Grouping;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            options = new Option[count];
            for (int i = 0; i < count; i++)
            {
                var option = new Option { Name = name + i, TabIndex = i };
                options[i] = option;
                option.CheckedChanged += (sender, args) =>
                {
                    if (option.Checked) SelectionChanged?.Invoke(this, EventArgs.Empty);
                };
                Controls.Add(option);
            }
        }

        internal int SelectedIndex
        {
            get { return Array.FindIndex(options, option => option.Checked); }
            set { options[value].Checked = true; }
        }

        internal string SelectedText { get { return options[SelectedIndex].Text; } }

        internal void SetLabels(params string[] labels)
        {
            for (int i = 0; i < options.Length; i++)
                options[i].AccessibleName = options[i].Text = labels[i];
        }

        protected override void OnLayout(LayoutEventArgs e)
        {
            base.OnLayout(e);
            if (options == null) return;
            int inset = Math.Max(2, (int)Math.Round(3 * DeviceDpi / 96.0));
            int width = Math.Max(0, ClientSize.Width - inset * 2);
            for (int i = 0; i < options.Length; i++)
            {
                if (options[i] == null) continue;
                int x = width * i / options.Length;
                int right = width * (i + 1) / options.Length;
                options[i].SetBounds(inset + x, inset, right - x, Math.Max(1, Height - inset * 2));
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            DialogPaint.Face(e.Graphics, ClientRectangle, 8 * DeviceDpi / 96f,
                SystemInformation.HighContrast ? SystemColors.Window : Paper.Hover);
        }

        private sealed class Option : RadioButton
        {
            private bool hovered;
            internal Option()
            {
                Appearance = Appearance.Button;
                AccessibleRole = AccessibleRole.RadioButton;
                Cursor = Cursors.Hand;
                TextAlign = ContentAlignment.MiddleCenter;
                SetStyle(ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor |
                         ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
                SetStyle(ControlStyles.Opaque, false);
                BackColor = Color.Transparent;
            }
            protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovered = true; Invalidate(); }
            protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovered = false; Invalidate(); }
            protected override void OnPaint(PaintEventArgs e)
            {
                bool contrast = SystemInformation.HighContrast;
                Color fill = contrast ? (Checked ? SystemColors.Highlight : SystemColors.Window) :
                    Checked ? Color.White : hovered ? Paper.Surface : Paper.Hover;
                Color ink = contrast ? (Checked ? SystemColors.HighlightText : SystemColors.WindowText) : Paper.Ink;
                DialogPaint.Face(e.Graphics, ClientRectangle, 6 * DeviceDpi / 96f, fill,
                    Checked && !contrast ? Paper.Line : (Color?)null);
                TextRenderer.DrawText(e.Graphics, Text, Checked ? Paper.Emphasis : Font, ClientRectangle,
                    ink, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding);
                if (Focused && ShowFocusCues)
                    ControlPaint.DrawFocusRectangle(e.Graphics, Rectangle.Inflate(ClientRectangle, -3, -3), ink, fill);
            }
        }
    }

    internal sealed class DialogSwitch : CheckBox
    {
        internal DialogSwitch()
        {
            Cursor = Cursors.Hand;
            AccessibleRole = AccessibleRole.CheckButton;
            SetStyle(ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            // ButtonBase assumes the foreground owns every pixel. Paint the row's
            // background first so gaps around the label and track stay clean.
            SetStyle(ControlStyles.Opaque, false);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            float dpi = DeviceDpi / 96f;
            int width = (int)Math.Round(42 * dpi), height = (int)Math.Round(24 * dpi);
            var track = new Rectangle(Width - width - 1, (Height - height) / 2, width, height);
            bool contrast = SystemInformation.HighContrast;
            Color ink = contrast ? SystemColors.WindowText : Paper.Ink;
            Color fill = contrast ? (Checked ? SystemColors.Highlight : SystemColors.Window) :
                Checked ? Paper.Ink : Paper.Hover;
            DialogPaint.Face(e.Graphics, track, height / 2f, fill,
                contrast ? SystemColors.WindowText : (Checked ? Paper.Ink : Paper.Line));
            int inset = Math.Max(2, (int)Math.Round(3 * dpi));
            int diameter = height - inset * 2;
            int x = Checked ? track.Right - inset - diameter : track.Left + inset;
            using (var brush = new SolidBrush(contrast ?
                (Checked ? SystemColors.HighlightText : SystemColors.WindowText) : Color.White))
                e.Graphics.FillEllipse(brush, x, track.Top + inset, diameter, diameter);
            var label = new Rectangle(0, 0, Math.Max(0, track.Left - inset), Height);
            TextRenderer.DrawText(e.Graphics, Text, Font, label, ink, TextFormatFlags.Left |
                TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding);
            if (Focused && ShowFocusCues)
                ControlPaint.DrawFocusRectangle(e.Graphics, ClientRectangle, ink, BackColor);
        }
    }

    internal static class DialogPaint
    {
        internal static void Face(Graphics graphics, Rectangle bounds, float radius, Color fill, Color? edge = null)
        {
            if (bounds.Width < 2 || bounds.Height < 2) return;
            var frame = new RectangleF(bounds.X + 0.5f, bounds.Y + 0.5f, bounds.Width - 1, bounds.Height - 1);
            graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (var path = Paper.Rounded(frame, radius))
            using (var brush = new SolidBrush(fill))
            {
                graphics.FillPath(brush, path);
                if (edge.HasValue)
                    using (var pen = new Pen(edge.Value)) graphics.DrawPath(pen, path);
            }
        }
    }

    internal sealed class DialogAction : Button
    {
        private readonly bool primary;
        private bool hovered, pressed;
        internal DialogAction(bool primary)
        {
            this.primary = primary;
            Font = primary ? Paper.Emphasis : Paper.Body;
            Cursor = Cursors.Hand;
            SetStyle(ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            SetStyle(ControlStyles.Opaque, false);
        }
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovered = true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovered = false; Invalidate(); }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); pressed = true; Invalidate(); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); pressed = false; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e)
        {
            bool contrast = SystemInformation.HighContrast;
            Color fill = contrast ? (primary ? SystemColors.Highlight : SystemColors.Window) :
                primary ? (hovered || pressed ? Paper.Muted : Paper.Ink) :
                hovered || pressed ? Paper.Hover : Color.White;
            if (!Enabled) fill = contrast ? SystemColors.Window : Paper.Hover;
            Color ink = Enabled ? (contrast ? (primary ? SystemColors.HighlightText : SystemColors.WindowText) :
                primary ? Color.White : Paper.Ink) : SystemColors.GrayText;
            DialogPaint.Face(e.Graphics, ClientRectangle, 7 * DeviceDpi / 96f, fill,
                contrast ? SystemColors.WindowText : primary ? fill : Paper.Line);
            TextRenderer.DrawText(e.Graphics, Text, Font, ClientRectangle, ink, TextFormatFlags.HorizontalCenter |
                TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
            if (Focused && ShowFocusCues)
                ControlPaint.DrawFocusRectangle(e.Graphics, Rectangle.Inflate(ClientRectangle, -4, -4), ink, fill);
        }
    }
}
