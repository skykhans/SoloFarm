using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("SoloFarm 开心农场 安装程序")]
[assembly: AssemblyProduct("SoloFarm 开心农场")]
[assembly: AssemblyCompany("SoloFarm")]
[assembly: AssemblyVersion("1.0.0.0")]

namespace SoloFarmInstaller
{
    internal static class NativeMethods
    {
        [DllImport("user32.dll")]
        internal static extern bool SetProcessDPIAware();
    }

    internal static class AppMeta
    {
        public static string Version = "1.0.0";
        public static string BuildKind = "standalone";

        public static void Load()
        {
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream s = asm.GetManifestResourceStream("SoloFarm.manifest.txt"))
                {
                    if (s == null) return;
                    using (StreamReader sr = new StreamReader(s, Encoding.UTF8))
                    {
                        string line;
                        while ((line = sr.ReadLine()) != null)
                        {
                            int idx = line.IndexOf('=');
                            if (idx <= 0) continue;
                            string k = line.Substring(0, idx).Trim();
                            string v = line.Substring(idx + 1).Trim();
                            if (k == "version" && v.Length > 0) Version = v;
                            else if (k == "kind" && v.Length > 0) BuildKind = v;
                        }
                    }
                }
            }
            catch { }
        }

        public static Icon LoadEmbeddedIcon()
        {
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream s = asm.GetManifestResourceStream("SoloFarm.app.ico"))
                {
                    if (s != null) return new Icon(s);
                }
            }
            catch { }
            return SystemIcons.Application;
        }
    }

    internal static class ShellHelper
    {
        public const string UninstallRegKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\SoloFarm";
        public const string AppTitle = "SoloFarm 开心农场";
        public const string GameExeName = "SoloFarm.exe";
        public const string IconFileName = "SoloFarm.ico";

        public static string GetDefaultInstallDir()
        {
            string localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(Path.Combine(localAppData, "Programs"), "SoloFarm");
        }

        public static string GetStartMenuDir()
        {
            string programs = Environment.GetFolderPath(Environment.SpecialFolder.Programs);
            return Path.Combine(programs, AppTitle);
        }

        public static string GetDesktopShortcutPath()
        {
            string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            return Path.Combine(desktop, AppTitle + ".lnk");
        }

        public static string GetSaveDataDir()
        {
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            return Path.Combine(Path.Combine(Path.Combine(appData, "Godot"), "app_userdata"), AppTitle);
        }

        public static void CreateShortcut(string lnkPath, string targetPath, string workDir, string iconPath, string desc)
        {
            string dir = Path.GetDirectoryName(lnkPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) return;
            object shell = null;
            object shortcut = null;
            try
            {
                shell = Activator.CreateInstance(shellType);
                shortcut = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { lnkPath });
                Type scType = shortcut.GetType();
                scType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, shortcut, new object[] { targetPath });
                scType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, shortcut, new object[] { workDir });
                if (!string.IsNullOrEmpty(iconPath) && File.Exists(iconPath))
                {
                    scType.InvokeMember("IconLocation", BindingFlags.SetProperty, null, shortcut, new object[] { iconPath + ",0" });
                }
                scType.InvokeMember("Description", BindingFlags.SetProperty, null, shortcut, new object[] { desc });
                scType.InvokeMember("Save", BindingFlags.InvokeMethod, null, shortcut, null);
            }
            finally
            {
                if (shortcut != null && Marshal.IsComObject(shortcut)) Marshal.FinalReleaseComObject(shortcut);
                if (shell != null && Marshal.IsComObject(shell)) Marshal.FinalReleaseComObject(shell);
            }
        }

        public static void KillRunningGame(string installDir)
        {
            try
            {
                string expected = Path.GetFullPath(Path.Combine(installDir, GameExeName)).ToLowerInvariant();
                Process[] procs = Process.GetProcessesByName("SoloFarm");
                foreach (Process p in procs)
                {
                    try
                    {
                        string path = p.MainModule != null ? p.MainModule.FileName.ToLowerInvariant() : "";
                        if (path == expected)
                        {
                            p.Kill();
                            p.WaitForExit(2500);
                        }
                    }
                    catch { }
                    finally { p.Dispose(); }
                }
            }
            catch { }
        }
    }

#if !UNINSTALLER_ONLY
    internal sealed class SetupForm : Form
    {
        private readonly Color ColCream = Color.FromArgb(251, 245, 230);
        private readonly Color ColCard = Color.FromArgb(245, 236, 214);
        private readonly Color ColJade = Color.FromArgb(51, 111, 74);
        private readonly Color ColGold = Color.FromArgb(227, 173, 62);
        private readonly Color ColInk = Color.FromArgb(71, 41, 20);
        private readonly Color ColMuted = Color.FromArgb(116, 86, 56);

        private TextBox _pathBox;
        private Button _browseBtn;
        private CheckBox _chkDesktop;
        private CheckBox _chkStartMenu;
        private CheckBox _chkLaunchAfter;
        private ProgressBar _progress;
        private Label _statusLbl;
        private Button _actionBtn;
        private Button _cancelBtn;

        private bool _installing = false;
        private bool _completed = false;

        public SetupForm()
        {
            AppMeta.Load();
            this.Text = "SoloFarm 开心农场 · Windows 安装向导 v" + AppMeta.Version;
            this.Icon = AppMeta.LoadEmbeddedIcon();
            this.FormBorderStyle = FormBorderStyle.FixedSingle;
            this.MaximizeBox = false;
            this.StartPosition = FormStartPosition.CenterScreen;
            this.ClientSize = new Size(560, 410);
            this.BackColor = ColCream;
            this.Font = new Font("Microsoft YaHei UI", 9.5f, FontStyle.Regular);

            BuildUI();
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (_installing)
            {
                e.Cancel = true;
                return;
            }
            base.OnFormClosing(e);
        }

        private void BuildUI()
        {
            Panel header = new Panel();
            header.Dock = DockStyle.Top;
            header.Height = 84;
            header.BackColor = ColJade;
            this.Controls.Add(header);

            Panel goldLine = new Panel();
            goldLine.Dock = DockStyle.Bottom;
            goldLine.Height = 4;
            goldLine.BackColor = ColGold;
            header.Controls.Add(goldLine);

            PictureBox iconBox = new PictureBox();
            iconBox.Size = new Size(54, 54);
            iconBox.Location = new Point(20, 14);
            iconBox.SizeMode = PictureBoxSizeMode.Zoom;
            iconBox.Image = this.Icon.ToBitmap();
            header.Controls.Add(iconBox);

            Label titleLbl = new Label();
            titleLbl.Text = "SoloFarm 开心农场";
            titleLbl.Font = new Font("Microsoft YaHei UI", 16f, FontStyle.Bold);
            titleLbl.ForeColor = Color.FromArgb(255, 248, 228);
            titleLbl.Location = new Point(86, 13);
            titleLbl.AutoSize = true;
            header.Controls.Add(titleLbl);

            Label subLbl = new Label();
            subLbl.Text = string.Format("国风Q版水彩田园 · 高帧率桌面版  (v{0})", AppMeta.Version);
            subLbl.Font = new Font("Microsoft YaHei UI", 9.5f, FontStyle.Regular);
            subLbl.ForeColor = Color.FromArgb(232, 240, 216);
            subLbl.Location = new Point(88, 46);
            subLbl.AutoSize = true;
            header.Controls.Add(subLbl);

            Label dirTitle = new Label();
            dirTitle.Text = "安装目录（无需管理员权限，支持随时一键卸载）：";
            dirTitle.ForeColor = ColInk;
            dirTitle.Font = new Font("Microsoft YaHei UI", 9.5f, FontStyle.Bold);
            dirTitle.Location = new Point(24, 104);
            dirTitle.AutoSize = true;
            this.Controls.Add(dirTitle);

            _pathBox = new TextBox();
            _pathBox.Location = new Point(24, 130);
            _pathBox.Size = new Size(420, 28);
            _pathBox.Text = ShellHelper.GetDefaultInstallDir();
            _pathBox.BackColor = Color.White;
            _pathBox.ForeColor = ColInk;
            this.Controls.Add(_pathBox);

            _browseBtn = new Button();
            _browseBtn.Text = "浏览...";
            _browseBtn.Location = new Point(454, 129);
            _browseBtn.Size = new Size(82, 28);
            _browseBtn.FlatStyle = FlatStyle.Flat;
            _browseBtn.BackColor = ColCard;
            _browseBtn.ForeColor = ColInk;
            _browseBtn.Click += OnBrowseClick;
            this.Controls.Add(_browseBtn);

            GroupBox optBox = new GroupBox();
            optBox.Text = "快捷方式与启动选项";
            optBox.ForeColor = ColInk;
            optBox.Location = new Point(24, 174);
            optBox.Size = new Size(512, 102);
            optBox.BackColor = ColCard;
            this.Controls.Add(optBox);

            _chkDesktop = new CheckBox();
            _chkDesktop.Text = "创建桌面快捷方式";
            _chkDesktop.Checked = true;
            _chkDesktop.Location = new Point(18, 26);
            _chkDesktop.AutoSize = true;
            optBox.Controls.Add(_chkDesktop);

            _chkStartMenu = new CheckBox();
            _chkStartMenu.Text = "添加到 Windows 开始菜单并注册“应用和功能”卸载入口";
            _chkStartMenu.Checked = true;
            _chkStartMenu.Location = new Point(18, 56);
            _chkStartMenu.AutoSize = true;
            optBox.Controls.Add(_chkStartMenu);

            _chkLaunchAfter = new CheckBox();
            _chkLaunchAfter.Text = "安装完成后立即启动游戏";
            _chkLaunchAfter.Checked = true;
            _chkLaunchAfter.Location = new Point(230, 26);
            _chkLaunchAfter.AutoSize = true;
            optBox.Controls.Add(_chkLaunchAfter);

            _statusLbl = new Label();
            _statusLbl.Text = "准备就绪，点击“立即安装”即可开始。";
            _statusLbl.ForeColor = ColMuted;
            _statusLbl.Location = new Point(24, 294);
            _statusLbl.Size = new Size(512, 22);
            this.Controls.Add(_statusLbl);

            _progress = new ProgressBar();
            _progress.Location = new Point(24, 320);
            _progress.Size = new Size(512, 20);
            _progress.Style = ProgressBarStyle.Continuous;
            _progress.Minimum = 0;
            _progress.Maximum = 100;
            this.Controls.Add(_progress);

            _actionBtn = new Button();
            _actionBtn.Text = "立即安装";
            _actionBtn.Location = new Point(316, 358);
            _actionBtn.Size = new Size(124, 34);
            _actionBtn.FlatStyle = FlatStyle.Flat;
            _actionBtn.FlatAppearance.BorderSize = 0;
            _actionBtn.BackColor = ColJade;
            _actionBtn.ForeColor = Color.White;
            _actionBtn.Font = new Font("Microsoft YaHei UI", 10f, FontStyle.Bold);
            _actionBtn.Click += OnActionClick;
            this.Controls.Add(_actionBtn);

            _cancelBtn = new Button();
            _cancelBtn.Text = "取消";
            _cancelBtn.Location = new Point(450, 358);
            _cancelBtn.Size = new Size(86, 34);
            _cancelBtn.FlatStyle = FlatStyle.Flat;
            _cancelBtn.BackColor = ColCard;
            _cancelBtn.ForeColor = ColInk;
            _cancelBtn.Click += delegate { if (!_installing) this.Close(); };
            this.Controls.Add(_cancelBtn);
        }

        private void OnBrowseClick(object sender, EventArgs e)
        {
            using (FolderBrowserDialog dlg = new FolderBrowserDialog())
            {
                dlg.Description = "请选择 SoloFarm 开心农场的安装目录";
                dlg.SelectedPath = _pathBox.Text;
                if (dlg.ShowDialog(this) == DialogResult.OK && !string.IsNullOrWhiteSpace(dlg.SelectedPath))
                {
                    string p = dlg.SelectedPath.Trim();
                    if (!p.EndsWith("SoloFarm", StringComparison.OrdinalIgnoreCase))
                    {
                        p = Path.Combine(p, "SoloFarm");
                    }
                    _pathBox.Text = p;
                }
            }
        }

        private void OnActionClick(object sender, EventArgs e)
        {
            if (_completed)
            {
                if (_chkLaunchAfter.Checked)
                {
                    string exe = Path.Combine(_pathBox.Text.Trim(), ShellHelper.GameExeName);
                    if (File.Exists(exe))
                    {
                        Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = _pathBox.Text.Trim() });
                    }
                }
                this.Close();
                return;
            }

            if (_installing) return;
            string targetDir = _pathBox.Text.Trim();
            if (string.IsNullOrEmpty(targetDir))
            {
                MessageBox.Show(this, "请指定有效的安装目录。", "提示", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }

            _installing = true;
            _pathBox.Enabled = false;
            _browseBtn.Enabled = false;
            _chkDesktop.Enabled = false;
            _chkStartMenu.Enabled = false;
            _actionBtn.Enabled = false;
            _cancelBtn.Enabled = false;

            bool mkDesktop = _chkDesktop.Checked;
            bool mkStart = _chkStartMenu.Checked;

            Thread worker = new Thread(delegate()
            {
                try
                {
                    RunInstall(targetDir, mkDesktop, mkStart, delegate(int pct, string msg)
                    {
                        this.BeginInvoke((MethodInvoker)delegate
                        {
                            _progress.Value = Math.Max(0, Math.Min(100, pct));
                            _statusLbl.Text = msg;
                        });
                    });

                    this.BeginInvoke((MethodInvoker)delegate
                    {
                        _installing = false;
                        _completed = true;
                        _progress.Value = 100;
                        _statusLbl.Text = "安装成功！已为您准备好开始游戏。";
                        _actionBtn.Enabled = true;
                        _actionBtn.Text = "完成";
                        _actionBtn.BackColor = ColGold;
                        _actionBtn.ForeColor = ColInk;
                        _cancelBtn.Visible = false;
                    });
                }
                catch (Exception ex)
                {
                    this.BeginInvoke((MethodInvoker)delegate
                    {
                        _installing = false;
                        _pathBox.Enabled = true;
                        _browseBtn.Enabled = true;
                        _chkDesktop.Enabled = true;
                        _chkStartMenu.Enabled = true;
                        _actionBtn.Enabled = true;
                        _cancelBtn.Enabled = true;
                        _statusLbl.Text = "安装失败：" + ex.Message;
                        MessageBox.Show(this, "安装过程出现错误：\n" + ex.ToString(), "安装失败", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    });
                }
            });
            worker.IsBackground = true;
            worker.Start();
        }

        public static void RunInstall(string installDir, bool createDesktop, bool createStartMenu, Action<int, string> onProgress)
        {
            if (onProgress != null) onProgress(5, "正在准备安装目录...");
            ShellHelper.KillRunningGame(installDir);
            Directory.CreateDirectory(installDir);

            long totalBytesExtracted = 0;
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream rawStream = asm.GetManifestResourceStream("SoloFarm.payload.gz"))
            {
                if (rawStream == null)
                {
                    throw new InvalidOperationException("安装包内缺少游戏资源载荷 (payload.gz)。");
                }
                using (GZipStream gz = new GZipStream(rawStream, CompressionMode.Decompress))
                using (BinaryReader br = new BinaryReader(gz, Encoding.UTF8))
                {
                    int fileCount = br.ReadInt32();
                    byte[] buffer = new byte[81920];
                    for (int i = 0; i < fileCount; i++)
                    {
                        string relPath = br.ReadString();
                        long fileLen = br.ReadInt64();
                        string safeRel = relPath.Replace('/', Path.DirectorySeparatorChar).TrimStart('\\');
                        string destPath = Path.Combine(installDir, safeRel);
                        string parent = Path.GetDirectoryName(destPath);
                        if (!string.IsNullOrEmpty(parent) && !Directory.Exists(parent))
                        {
                            Directory.CreateDirectory(parent);
                        }

                        if (onProgress != null)
                        {
                            int pct = 10 + (int)Math.Round(75.0 * (i + 1) / Math.Max(1, fileCount));
                            onProgress(pct, "正在解压: " + safeRel);
                        }

                        using (FileStream fs = new FileStream(destPath, FileMode.Create, FileAccess.Write, FileShare.None))
                        {
                            long remaining = fileLen;
                            while (remaining > 0)
                            {
                                int toRead = (int)Math.Min(buffer.Length, remaining);
                                int read = br.Read(buffer, 0, toRead);
                                if (read <= 0) throw new EndOfStreamException("文件解压意外中断: " + relPath);
                                fs.Write(buffer, 0, read);
                                remaining -= read;
                            }
                        }
                        totalBytesExtracted += fileLen;
                    }
                }
            }

            string gameExe = Path.Combine(installDir, ShellHelper.GameExeName);
            string uninstExe = Path.Combine(installDir, "Uninstall.exe");
            string iconPath = Path.Combine(installDir, ShellHelper.IconFileName);
            if (!File.Exists(iconPath)) iconPath = gameExe;

            if (onProgress != null) onProgress(90, "正在创建快捷方式与卸载注册信息...");

            if (createDesktop)
            {
                ShellHelper.CreateShortcut(
                    ShellHelper.GetDesktopShortcutPath(),
                    gameExe,
                    installDir,
                    iconPath,
                    "SoloFarm 开心农场 - 休闲农场模拟游戏"
                );
            }

            if (createStartMenu)
            {
                string smDir = ShellHelper.GetStartMenuDir();
                Directory.CreateDirectory(smDir);
                ShellHelper.CreateShortcut(
                    Path.Combine(smDir, ShellHelper.AppTitle + ".lnk"),
                    gameExe,
                    installDir,
                    iconPath,
                    "启动 SoloFarm 开心农场"
                );
                if (File.Exists(uninstExe))
                {
                    ShellHelper.CreateShortcut(
                        Path.Combine(smDir, "卸载 SoloFarm 开心农场.lnk"),
                        uninstExe,
                        installDir,
                        iconPath,
                        "卸载 SoloFarm 开心农场"
                    );
                }
            }

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(ShellHelper.UninstallRegKey))
            {
                if (key != null)
                {
                    key.SetValue("DisplayName", ShellHelper.AppTitle, RegistryValueKind.String);
                    key.SetValue("DisplayVersion", AppMeta.Version, RegistryValueKind.String);
                    key.SetValue("Publisher", "SoloFarm", RegistryValueKind.String);
                    key.SetValue("InstallLocation", installDir, RegistryValueKind.String);
                    key.SetValue("DisplayIcon", iconPath + ",0", RegistryValueKind.String);
                    key.SetValue("UninstallString", "\"" + uninstExe + "\"", RegistryValueKind.String);
                    key.SetValue("QuietUninstallString", "\"" + uninstExe + "\" /S", RegistryValueKind.String);
                    key.SetValue("EstimatedSize", (int)Math.Max(1024, totalBytesExtracted / 1024), RegistryValueKind.DWord);
                    key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                }
            }

            if (onProgress != null) onProgress(100, "安装完成");
        }
    }
#endif

    internal sealed class UninstallForm : Form
    {
        private readonly string _installDir;
        private CheckBox _chkSave;
        private Button _uninstBtn;
        private Button _cancelBtn;

        public UninstallForm(string installDir)
        {
            AppMeta.Load();
            _installDir = installDir;
            this.Text = "卸载 SoloFarm 开心农场";
            this.Icon = AppMeta.LoadEmbeddedIcon();
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            this.StartPosition = FormStartPosition.CenterScreen;
            this.ClientSize = new Size(460, 210);
            this.BackColor = Color.FromArgb(251, 245, 230);
            this.Font = new Font("Microsoft YaHei UI", 9.5f, FontStyle.Regular);

            Label msg = new Label();
            msg.Text = "确定要从以下目录卸载 SoloFarm 开心农场吗？\n" + _installDir;
            msg.ForeColor = Color.FromArgb(71, 41, 20);
            msg.Location = new Point(22, 20);
            msg.Size = new Size(416, 52);
            this.Controls.Add(msg);

            _chkSave = new CheckBox();
            _chkSave.Text = "同时删除本地农场存档 (AppData\\Godot\\app_userdata)";
            _chkSave.Checked = false;
            _chkSave.ForeColor = Color.FromArgb(146, 46, 30);
            _chkSave.Location = new Point(22, 86);
            _chkSave.AutoSize = true;
            this.Controls.Add(_chkSave);

            _uninstBtn = new Button();
            _uninstBtn.Text = "确认卸载";
            _uninstBtn.Location = new Point(236, 150);
            _uninstBtn.Size = new Size(102, 34);
            _uninstBtn.FlatStyle = FlatStyle.Flat;
            _uninstBtn.FlatAppearance.BorderSize = 0;
            _uninstBtn.BackColor = Color.FromArgb(178, 52, 38);
            _uninstBtn.ForeColor = Color.White;
            _uninstBtn.Click += delegate
            {
                RunUninstall(_installDir, _chkSave.Checked, false);
                MessageBox.Show(this, "SoloFarm 开心农场已卸载完毕。", "卸载完成", MessageBoxButtons.OK, MessageBoxIcon.Information);
                this.Close();
            };
            this.Controls.Add(_uninstBtn);

            _cancelBtn = new Button();
            _cancelBtn.Text = "取消";
            _cancelBtn.Location = new Point(350, 150);
            _cancelBtn.Size = new Size(88, 34);
            _cancelBtn.FlatStyle = FlatStyle.Flat;
            _cancelBtn.BackColor = Color.FromArgb(242, 232, 208);
            _cancelBtn.Click += delegate { this.Close(); };
            this.Controls.Add(_cancelBtn);
        }

        public static void RunUninstall(string installDir, bool deleteSave, bool silent)
        {
            ShellHelper.KillRunningGame(installDir);

            try
            {
                string desktopLnk = ShellHelper.GetDesktopShortcutPath();
                if (File.Exists(desktopLnk)) File.Delete(desktopLnk);
            }
            catch { }

            try
            {
                string smDir = ShellHelper.GetStartMenuDir();
                if (Directory.Exists(smDir)) Directory.Delete(smDir, true);
            }
            catch { }

            try
            {
                Registry.CurrentUser.DeleteSubKeyTree(ShellHelper.UninstallRegKey, false);
            }
            catch { }

            if (deleteSave)
            {
                try
                {
                    string saveDir = ShellHelper.GetSaveDataDir();
                    if (Directory.Exists(saveDir)) Directory.Delete(saveDir, true);
                }
                catch { }
            }

            string selfExe = Path.GetFullPath(Assembly.GetExecutingAssembly().Location).ToLowerInvariant();
            if (Directory.Exists(installDir))
            {
                foreach (string f in Directory.GetFiles(installDir, "*", SearchOption.AllDirectories))
                {
                    if (Path.GetFullPath(f).ToLowerInvariant() == selfExe) continue;
                    try { File.Delete(f); } catch { }
                }
                foreach (string d in Directory.GetDirectories(installDir))
                {
                    try { Directory.Delete(d, true); } catch { }
                }

                // Schedule deferred folder cleanup after Uninstall.exe exits
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo();
                    psi.FileName = "cmd.exe";
                    psi.Arguments = string.Format("/c ping 127.0.0.1 -n 2 >nul & rmdir /s /q \"{0}\"", installDir);
                    psi.CreateNoWindow = true;
                    psi.UseShellExecute = false;
                    psi.WindowStyle = ProcessWindowStyle.Hidden;
                    Process.Start(psi);
                }
                catch { }
            }
        }
    }

    internal static class Program
    {
        [STAThread]
        private static int Main(string[] args)
        {
            NativeMethods.SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            AppMeta.Load();

            bool silent = false;
#if UNINSTALLER_ONLY
            bool deleteSave = false;
#endif
            string customDir = null;

            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i].Trim();
                if (a.Equals("/S", StringComparison.OrdinalIgnoreCase) ||
                    a.Equals("/silent", StringComparison.OrdinalIgnoreCase) ||
                    a.Equals("--silent", StringComparison.OrdinalIgnoreCase))
                {
                    silent = true;
                }
#if UNINSTALLER_ONLY
                else if (a.Equals("/DELETE_SAVE", StringComparison.OrdinalIgnoreCase))
                {
                    deleteSave = true;
                }
#endif
                else if (a.StartsWith("/D=", StringComparison.OrdinalIgnoreCase))
                {
                    customDir = a.Substring(3).Trim().Trim('"');
                }
            }

#if UNINSTALLER_ONLY
            string installDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            if (!string.IsNullOrEmpty(customDir)) installDir = customDir;
            if (silent)
            {
                UninstallForm.RunUninstall(installDir, deleteSave, true);
                return 0;
            }
            Application.Run(new UninstallForm(installDir));
            return 0;
#else
            if (silent)
            {
                string targetDir = string.IsNullOrEmpty(customDir) ? ShellHelper.GetDefaultInstallDir() : customDir;
                SetupForm.RunInstall(targetDir, true, true, null);
                return 0;
            }
            Application.Run(new SetupForm());
            return 0;
#endif
        }
    }
}
