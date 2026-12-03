using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace ReTime
{
    internal static class WindowSurface
    {
        internal static float RadiusFor(Form window)
        {
            float radius = 20f * window.DeviceDpi / 96f;
            return Math.Min(radius, Math.Min(window.ClientSize.Width, window.ClientSize.Height) / 2f);
        }

        internal static GraphicsPath OutlineFor(Form window)
        {
            return Paper.Rounded(window.ClientRectangle, RadiusFor(window));
        }

        // The inset content region keeps child windows inside the edge, including
        // a docked header or footer that fills an entire side of the window.
        internal static void Apply(Form window, Control content)
        {
            int border = Math.Max(1, (int)Math.Round(window.DeviceDpi / 96f));
            var bounds = Rectangle.Inflate(window.ClientRectangle, -border, -border);
            if (bounds.Width < 1 || bounds.Height < 1) return;

            window.BackColor = SystemInformation.HighContrast ? SystemColors.WindowFrame : Paper.Line;
            content.Bounds = bounds;
            using (var outline = OutlineFor(window))
                window.Region = new Region(outline);
            using (var inner = Paper.Rounded(content.ClientRectangle, RadiusFor(window) - border))
                content.Region = new Region(inner);
        }
    }
}
