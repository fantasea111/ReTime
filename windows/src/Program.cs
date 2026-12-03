using System;
using System.Threading;
using System.Windows.Forms;

using static ReTime.UiLanguage;

namespace ReTime
{
    internal static class Program
    {
        [STAThread]
        private static int Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            try
            {
                using (var reveal = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\ReTime.Windows.Show.1"))
                using (var instance = new Mutex(false, @"Local\ReTime.Windows.1"))
                {
                    bool first;
                    try { first = instance.WaitOne(0); }
                    catch (AbandonedMutexException) { first = true; }
                    if (!first)
                    {
                        reveal.Set();
                        return 0;
                    }
                    try
                    {
                        using (var window = new MainForm(new ReTimeStore()))
                        using (var tick = new System.Windows.Forms.Timer { Interval = 300 })
                        {
                            tick.Tick += delegate { if (reveal.WaitOne(0)) window.RevealBoard(); };
                            tick.Start();
                            Application.Run(window);
                        }
                    }
                    finally { instance.ReleaseMutex(); }
                }
                return 0;
            }
            catch (Exception error)
            {
                MessageBox.Show(T("ReTime 无法启动。请检查本地数据目录和写入权限。\n\n", "ReTime could not start. Check the local data folder and its write permissions.\n\n") + error.Message,
                    "ReTime", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
    }
}
