// Groove Mod Loader - the Windows setup program (a window instead of Install.bat).
// Built by build.cmd with the C# compiler that comes with Windows (C# 5, .NET 4.x).
// Everything it installs is inside it: payload.zip (the loader's scripts and the
// example mods), the banner picture and the icon.
//
//   GrooveModLoader-Setup.exe                    the window
//   ... --uninstall                              the window, in remove mode
//   ... --game <folder>                          put this game folder first in the list
//   ... --silent [--uninstall] --game <folder> [--no-examples] [--remove-mods] [--log <file>]
//   ... --shots <folder>                         save a picture of every page (for the docs)
//   ... --auto <png> --game <folder>             self-test: the window presses its own buttons
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

static class Ui
{
    public static readonly Color Ink = Color.FromArgb(0, 12, 24);
    public static readonly Color Card = Color.FromArgb(8, 24, 40);
    public static readonly Color Line = Color.FromArgb(40, 62, 86);
    public static readonly Color Text = Color.FromArgb(234, 242, 250);
    public static readonly Color Dim = Color.FromArgb(142, 162, 184);
    public static readonly Color Cyan = Color.FromArgb(24, 176, 232);
    public static readonly Color CyanHot = Color.FromArgb(70, 200, 245);
    public static readonly Color Red = Color.FromArgb(255, 110, 110);
    public static float Scale = 1f;

    public static int S(int v) { return (int)Math.Round(v * Scale); }
    public static Rectangle R(int x, int y, int w, int h) { return new Rectangle(S(x), S(y), S(w), S(h)); }
    public static Font F(float pt) { return new Font("Segoe UI", pt); }
    public static Font FB(float pt) { return new Font("Segoe UI Semibold", pt); }

    public static GraphicsPath Round(RectangleF r, float rad)
    {
        var p = new GraphicsPath();
        float d = Math.Min(rad * 2, Math.Min(r.Width, r.Height));
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    public static void Smooth(Graphics g)
    {
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
    }

    /// The ring chasing its tail, the same one as the game's loading screen.
    public static void Ring(Graphics g, RectangleF box, float turn, Color c)
    {
        const int pieces = 30;
        float w = Math.Max(2f, box.Width * 0.12f);
        var r = RectangleF.Inflate(box, -w, -w);
        for (int i = 0; i < pieces; i++)
        {
            float k = (i + 1) / (float)pieces;
            using (var pen = new Pen(Color.FromArgb((int)(255 * k * k), c), w))
            {
                pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
                g.DrawArc(pen, r, turn * 360f - 288f + 288f * i / pieces, 288f / pieces + 1f);
            }
        }
    }
}

class Game
{
    public string Dir;
    public string Loader = "";   // the mod loader version installed there, "" for none
    public string GameVersion = "";
}

static class Engine
{
    public const string MarkStart = "; >>> Groove Mod Loader (Uninstall.bat removes this block)";
    public const string MarkEnd = "; <<< Groove Mod Loader";
    const string UninstKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\GrooveModLoader";
    static readonly UTF8Encoding Utf8 = new UTF8Encoding(false);

    public static Stream Res(string name) { return Assembly.GetExecutingAssembly().GetManifestResourceStream(name); }

    static string version;
    public static string Version
    {
        get
        {
            if (version == null)
            {
                version = "?";
                using (var zip = new ZipArchive(Res("payload.zip"), ZipArchiveMode.Read))
                using (var r = new StreamReader(zip.GetEntry("modloader/mod_loader.gd").Open()))
                {
                    var m = Regex.Match(r.ReadToEnd(), "const VERSION := \"([^\"]+)\"");
                    if (m.Success) version = m.Groups[1].Value;
                }
            }
            return version;
        }
    }

    // ---- Finding the game -------------------------------------------------

    static bool NotTheGame(string exe)
    {
        string n = Path.GetFileName(exe).ToLowerInvariant();
        return n.Contains("setup") || n.Contains("modloader") || n.Contains("uninstall");
    }

    /// strict: what the scan accepts (Groove.exe with its .pck, or the game's source folder).
    /// loose: what Browse accepts (any Groove*.exe that is not an installer).
    public static bool IsGroove(string dir, bool strict)
    {
        try
        {
            if (string.IsNullOrEmpty(dir) || !Directory.Exists(dir)) return false;
            string proj = Path.Combine(dir, "project.godot");
            if (File.Exists(proj) && File.ReadAllText(proj).Contains("config/name=\"Groove\"")) return true;
            if (strict)
                return File.Exists(Path.Combine(dir, "Groove.exe")) && File.Exists(Path.Combine(dir, "Groove.pck"));
            foreach (string exe in Directory.GetFiles(dir, "Groove*.exe"))
                if (!NotTheGame(exe)) return true;
        }
        catch (Exception) { }
        return false;
    }

    public static Game Describe(string dir)
    {
        var g = new Game();
        g.Dir = Path.GetFullPath(dir).TrimEnd('\\');
        try
        {
            string script = Path.Combine(g.Dir, "modloader", "mod_loader.gd");
            string cfg = Path.Combine(g.Dir, "override.cfg");
            if (File.Exists(script) && File.Exists(cfg) && File.ReadAllText(cfg).Contains("GrooveModLoader="))
            {
                var m = Regex.Match(File.ReadAllText(script), "const VERSION := \"([^\"]+)\"");
                g.Loader = m.Success ? m.Groups[1].Value : "?";
            }
            // Windows' app list knows the version the game's own installer put there.
            using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\Groove"))
                if (k != null && string.Equals(((k.GetValue("InstallLocation") as string) ?? "").TrimEnd('\\'), g.Dir, StringComparison.OrdinalIgnoreCase))
                    g.GameVersion = (k.GetValue("DisplayVersion") as string) ?? "";
            string exe = Path.Combine(g.Dir, "Groove.exe");
            if (g.GameVersion == "" && File.Exists(exe))
            {
                string v = FileVersionInfo.GetVersionInfo(exe).ProductVersion ?? "";
                if (Regex.IsMatch(v, @"^\d+\.\d+\.\d+$")) g.GameVersion = v;
            }
        }
        catch (Exception) { }
        return g;
    }

    static string ShortcutTarget(string lnk)
    {
        try
        {
            if (!File.Exists(lnk)) return null;
            Type t = Type.GetTypeFromProgID("WScript.Shell");
            object shell = Activator.CreateInstance(t);
            object sc = t.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { lnk });
            return sc.GetType().InvokeMember("TargetPath", BindingFlags.GetProperty, null, sc, null) as string;
        }
        catch (Exception) { return null; }
    }

    static void Walk(string dir, int depth, List<string> found, Stopwatch clock)
    {
        if (clock.ElapsedMilliseconds > 2500) return;
        try
        {
            if (IsGroove(dir, true)) { found.Add(dir); return; }
            if (depth <= 0) return;
            foreach (string sub in Directory.GetDirectories(dir))
            {
                string n = Path.GetFileName(sub);
                if (n.StartsWith(".") || n.StartsWith("$") || n == "node_modules" || n == "Windows" || n == "AppData") continue;
                Walk(sub, depth - 1, found, clock);
            }
        }
        catch (Exception) { }
    }

    /// Every Groove on this computer that we can find without asking, best guess first.
    public static List<Game> Scan(string given)
    {
        var games = new List<Game>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (!string.IsNullOrEmpty(given) && IsGroove(given, false))
        {
            var g = Describe(given);
            seen.Add(g.Dir); games.Add(g);
        }
        var dirs = new List<string>();
        // 1. Where the game's own installer says it put it.
        try
        {
            using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Groove"))
                if (k != null) dirs.Add(k.GetValue("InstallDir") as string);
            using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\Groove"))
                if (k != null) dirs.Add(k.GetValue("InstallLocation") as string);
        }
        catch (Exception) { }
        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        dirs.Add(Path.Combine(local, "Programs", "Groove"));
        // 2. A Groove that is running right now.
        try
        {
            foreach (var p in Process.GetProcessesByName("Groove"))
                try { dirs.Add(Path.GetDirectoryName(p.MainModule.FileName)); } catch (Exception) { }
        }
        catch (Exception) { }
        // 3. Shortcuts on the desktop and in the Start menu.
        foreach (var folder in new[] { Environment.SpecialFolder.DesktopDirectory, Environment.SpecialFolder.Programs })
        {
            string target = ShortcutTarget(Path.Combine(Environment.GetFolderPath(folder), "Groove.lnk"));
            if (!string.IsNullOrEmpty(target)) dirs.Add(Path.GetDirectoryName(target));
        }
        // 4. This program unzipped inside (or beside) the game.
        string here = Path.GetDirectoryName(Application.ExecutablePath);
        for (int i = 0; i < 3 && here != null; i++) { dirs.Add(here); here = Path.GetDirectoryName(here); }
        // 5. A look through the usual places for an unzipped game.
        var clock = Stopwatch.StartNew();
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        foreach (string root in new[] { Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), Path.Combine(home, "Downloads"),
            Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), Path.Combine(home, "Games") })
            Walk(root, 3, dirs, clock);
        foreach (string pf in new[] { Environment.GetEnvironmentVariable("ProgramFiles"), Environment.GetEnvironmentVariable("ProgramFiles(x86)") })
            if (!string.IsNullOrEmpty(pf)) Walk(pf, 1, dirs, clock);
        try
        {
            foreach (var d in DriveInfo.GetDrives())
                if (d.DriveType == DriveType.Fixed && d.IsReady) Walk(d.RootDirectory.FullName, 2, dirs, clock);
        }
        catch (Exception) { }

        foreach (string d in dirs)
        {
            if (string.IsNullOrEmpty(d) || !IsGroove(d, true)) continue;
            var g = Describe(d);
            if (seen.Add(g.Dir)) games.Add(g);
        }
        return games;
    }

    // ---- Installing and removing -------------------------------------------

    static string RemoveBlock(string text)
    {
        return Regex.Replace(text, "(\\r?\\n)?" + Regex.Escape("; >>> Groove Mod Loader") + "[\\s\\S]*?" + Regex.Escape(MarkEnd) + "\\r?\\n?", "");
    }

    public static readonly string[] InstallSteps = { "Copy the mod loader into the game", "Make the mods folder", "Hook it up to the game", "Add the example mods", "Add it to Windows' app list" };
    public static readonly string[] RemoveSteps = { "Unhook it from the game", "Remove the mod loader", "Clear its settings", "Mods folder", "Take it off Windows' app list" };

    /// { id, version } of a mod's .zip, or null when it is not a mod we can read.
    static string[] ModInfo(Stream s)
    {
        try
        {
            using (var z = new ZipArchive(s, ZipArchiveMode.Read))
                foreach (var e in z.Entries)
                {
                    if (e.Name != "settings.json") continue;
                    using (var r = new StreamReader(e.Open()))
                    {
                        string t = r.ReadToEnd();
                        var id = Regex.Match(t, "\"id\"\\s*:\\s*\"([^\"]*)\"");
                        var v = Regex.Match(t, "\"version\"\\s*:\\s*\"([^\"]*)\"");
                        return id.Success ? new[] { id.Groups[1].Value, v.Groups[1].Value } : null;
                    }
                }
        }
        catch (Exception) { }
        return null;
    }

    static bool Newer(string a, string b)
    {
        string[] x = a.Split('.'), y = b.Split('.');
        for (int i = 0; i < Math.Max(x.Length, y.Length); i++)
        {
            int m = 0, n = 0;
            if (i < x.Length) int.TryParse(x[i], out m);
            if (i < y.Length) int.TryParse(y[i], out n);
            if (m != n) return m > n;
        }
        return false;
    }

    /// Puts one of our mods in the mods folder. Older copies of it are replaced, whatever their
    /// file is called; a newer one is left alone. Not there yet: added only if `add`.
    static void PutMod(ZipArchiveEntry mod, string mods, bool add)
    {
        var data = new MemoryStream();
        using (var s = mod.Open()) s.CopyTo(data);
        var ours = ModInfo(new MemoryStream(data.ToArray()));
        string target = Path.Combine(mods, mod.Name);
        var old = new List<string>();
        foreach (string f in Directory.GetFiles(mods, "*.zip"))
        {
            string[] info;
            using (var s = File.OpenRead(f)) info = ModInfo(s);
            if (info != null && info[0] == ours[0])
            {
                if (Newer(info[1], ours[1])) return;
                old.Add(f);
            }
            else if (info != null && string.Equals(f, target, StringComparison.OrdinalIgnoreCase))
                target = Path.Combine(mods, ours[0] + ".zip");      // someone else's mod has that file name
        }
        if (old.Count == 0 && !add) return;
        File.WriteAllBytes(target, data.ToArray());
        foreach (string f in old)
            if (!string.Equals(f, target, StringComparison.OrdinalIgnoreCase)) File.Delete(f);
    }

    public static void Install(string game, bool examples, Action<int> step)
    {
        string nl = "\r\n";
        // 1. The loader's scripts, in <game>\modloader.
        step(0);
        string dest = Path.Combine(game, "modloader");
        string mods = Path.Combine(game, "mods");
        Directory.CreateDirectory(dest);
        using (var zip = new ZipArchive(Res("payload.zip"), ZipArchiveMode.Read))
        {
            foreach (var e in zip.Entries)
                if (e.FullName.StartsWith("modloader/") && e.Name != "")
                    e.ExtractToFile(Path.Combine(dest, e.Name), true);
            foreach (string f in Directory.GetFiles(dest, "*.gd"))            // scripts only an older version had
                if (zip.GetEntry("modloader/" + Path.GetFileName(f)) == null) File.Delete(f);
            File.WriteAllText(Path.Combine(dest, ".gdignore"), "", Utf8);   // a game run from source must not import these
            File.WriteAllText(Path.Combine(dest, "INSTALLED.txt"), "Groove Mod Loader " + Version + ", installed " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + "." + nl
                + "To remove it: Windows Settings > Apps > Groove Mod Loader, or run the setup program again." + nl, Utf8);

            // 2. The mods folder.
            step(1);
            Directory.CreateDirectory(mods);
            File.WriteAllText(Path.Combine(mods, ".gdignore"), "", Utf8);

            // 3. override.cfg: tells Godot to start the loader with the game, and to open on
            //    dark blue (or the chosen splash picture) instead of the Godot logo.
            step(2);
            string cfg = Path.Combine(game, "override.cfg");
            string text = "";
            string app = "[application]" + nl + "boot_splash/show_image=false" + nl + "boot_splash/bg_color=Color(0, 0.047, 0.094, 1)" + nl + nl;
            if (File.Exists(cfg))
            {
                string old = File.ReadAllText(cfg);
                // An update keeps the splash picture the player chose.
                var m = Regex.Match(old, Regex.Escape("; >>> Groove Mod Loader") + "[^\\n]*\\n([\\s\\S]*?)\\[autoload\\]");
                if (m.Success && m.Groups[1].Value.Contains("boot_splash/image")) app = m.Groups[1].Value.Replace("\r\n", "\n").Replace("\n", nl);
                text = RemoveBlock(old);
                string backup = cfg + ".before-modloader";
                if (text.Trim() != "" && !File.Exists(backup)) File.Copy(cfg, backup);
            }
            string script = Path.Combine(dest, "mod_loader.gd").Replace('\\', '/');
            string block = MarkStart + nl + app + "[autoload]" + nl + "GrooveModLoader=\"*" + script + "\"" + nl + MarkEnd + nl;
            text = text.Trim() != "" ? text.TrimEnd() + nl + nl + block : block;
            File.WriteAllText(cfg, text, Utf8);

            // 4. The example mods (each one a .zip).
            step(3);
            foreach (var e in zip.Entries)
                if (e.FullName.StartsWith("mods/") && e.Name != "")
                    PutMod(e, mods, examples);
        }

        // 5. Windows' app list, with a copy of this program to remove it later.
        step(4);
        try
        {
            string home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "GrooveModLoader");
            string copy = Path.Combine(home, "GrooveModLoader-Setup.exe");
            Directory.CreateDirectory(home);
            if (!string.Equals(Application.ExecutablePath, copy, StringComparison.OrdinalIgnoreCase))
                File.Copy(Application.ExecutablePath, copy, true);
            using (var k = Registry.CurrentUser.CreateSubKey(UninstKey))
            {
                k.SetValue("DisplayName", "Groove Mod Loader");
                k.SetValue("DisplayVersion", Version);
                k.SetValue("Publisher", "TheRealFrog");
                k.SetValue("DisplayIcon", copy);
                k.SetValue("InstallLocation", game);
                k.SetValue("UninstallString", "\"" + copy + "\" --uninstall");
                k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
        }
        catch (Exception) { }   // the loader works without the app-list entry
    }

    public static void Uninstall(string game, bool removeMods, Action<int> step)
    {
        // 1. Unhook: take our block out of override.cfg (the file goes if nothing else is in it).
        step(0);
        string cfg = Path.Combine(game, "override.cfg");
        if (File.Exists(cfg))
        {
            string text = RemoveBlock(File.ReadAllText(cfg));
            if (text.Trim() != "") File.WriteAllText(cfg, text.TrimEnd() + "\r\n", Utf8); else File.Delete(cfg);
            if (File.Exists(cfg + ".before-modloader")) File.Delete(cfg + ".before-modloader");
        }
        // 2. The loader's scripts.
        step(1);
        string dest = Path.Combine(game, "modloader");
        if (Directory.Exists(dest)) Directory.Delete(dest, true);
        // 3. The loader's own files in Groove's save folder (unpacked zips, choices, the log, the opening picture).
        step(2);
        string roaming = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        foreach (string ud in new[] { Path.Combine(roaming, "Groove"), Path.Combine(roaming, @"Godot\app_userdata\Groove") })
            foreach (string f in new[] { "mod_loader_zips", "mod_loader.cfg", "mod_loader.log", "mod_loader_boot_splash.png" })
            {
                string p = Path.Combine(ud, f);
                if (Directory.Exists(p)) Directory.Delete(p, true); else if (File.Exists(p)) File.Delete(p);
            }
        // 4. The mods: kept unless asked, so a reinstall brings them back.
        step(3);
        string mods = Path.Combine(game, "mods");
        if (removeMods && Directory.Exists(mods)) Directory.Delete(mods, true);
        // 5. Windows' app list (kept when another game still has the loader).
        step(4);
        try
        {
            string other = null;
            using (var k = Registry.CurrentUser.OpenSubKey(UninstKey))
                if (k != null) other = k.GetValue("InstallLocation") as string;
            if (other == null || string.Equals(other.TrimEnd('\\'), game.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase) || Describe(other).Loader == "")
                Registry.CurrentUser.DeleteSubKeyTree(UninstKey, false);
        }
        catch (Exception) { }
    }

    /// After a removal: delete our copy of this program once it has closed.
    public static void RemoveOwnCopyLater()
    {
        try
        {
            using (var k = Registry.CurrentUser.OpenSubKey(UninstKey)) if (k != null) return;
            string home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "GrooveModLoader");
            if (!Directory.Exists(home)) return;
            var psi = new ProcessStartInfo("cmd.exe", "/c ping -n 3 127.0.0.1 >nul & rmdir /s /q \"" + home + "\"");
            psi.CreateNoWindow = true; psi.UseShellExecute = false; psi.WorkingDirectory = Path.GetTempPath();
            Process.Start(psi);
        }
        catch (Exception) { }
    }
}

// ---- The window's own controls (dark, drawn by hand) -------------------------

class Flat : Control
{
    protected bool hot, down;
    public Flat()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        BackColor = Ui.Ink; ForeColor = Ui.Text; Font = Ui.F(10f);
    }
    protected override void OnMouseEnter(EventArgs e) { hot = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hot = false; down = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
    protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }
    protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
    protected void Words(Graphics g, string s, Font f, Color c, Rectangle r, TextFormatFlags flags)
    {
        TextRenderer.DrawText(g, s, f, r, c, flags | TextFormatFlags.NoPrefix);
    }
}

/// kind 0: the main (cyan) button. 1: an outlined button. 2: a text link.
class Btn : Flat
{
    public int Kind;
    public Btn(string text, int kind) { Text = text; Kind = kind; Cursor = Cursors.Hand; Font = kind == 2 ? Ui.F(9.5f) : Ui.FB(10.5f); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        var r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        if (Kind == 2)
        {
            using (var f = new Font(Font, hot ? FontStyle.Underline : FontStyle.Regular))
                Words(g, Text, f, Enabled ? (hot ? Ui.CyanHot : Ui.Cyan) : Ui.Dim, ClientRectangle, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
            return;
        }
        using (var path = Ui.Round(r, Height / 2f))
        {
            if (Kind == 0)
            {
                Color fill = !Enabled ? Ui.Line : (down ? Ui.Cyan : (hot ? Ui.CyanHot : Ui.Cyan));
                using (var b = new SolidBrush(fill)) g.FillPath(b, path);
                Words(g, Text, Font, Enabled ? Ui.Ink : Ui.Dim, ClientRectangle, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
            }
            else
            {
                using (var b = new SolidBrush(hot ? Color.FromArgb(14, 40, 62) : Ui.Card)) g.FillPath(b, path);
                using (var pen = new Pen(hot ? Ui.Cyan : Ui.Line, Ui.Scale)) g.DrawPath(pen, path);
                Words(g, Text, Font, Ui.Text, ClientRectangle, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
            }
        }
    }
}

class Check : Flat
{
    public bool Checked;
    public Check(string text, bool on) { Text = text; Checked = on; Cursor = Cursors.Hand; }
    protected override void OnClick(EventArgs e) { Checked = !Checked; Invalidate(); base.OnClick(e); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        float s = Ui.S(20);
        var box = new RectangleF(0.5f, (Height - s) / 2f, s, s);
        using (var path = Ui.Round(box, Ui.S(5)))
        {
            using (var b = new SolidBrush(Checked ? Ui.Cyan : Ui.Card)) g.FillPath(b, path);
            using (var pen = new Pen(Checked ? Ui.Cyan : (hot ? Ui.Cyan : Ui.Line), Ui.Scale)) g.DrawPath(pen, path);
        }
        if (Checked)
            using (var pen = new Pen(Ui.Ink, Ui.Scale * 2.2f))
            {
                pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round;
                g.DrawLines(pen, new[] { new PointF(box.X + s * 0.24f, box.Y + s * 0.52f), new PointF(box.X + s * 0.43f, box.Y + s * 0.70f), new PointF(box.X + s * 0.77f, box.Y + s * 0.30f) });
            }
        Words(g, Text, Font, Ui.Text, new Rectangle((int)s + Ui.S(10), 0, Width - (int)s - Ui.S(10), Height), TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
    }
}

/// One found game: a card with a round marker, like the cards in the game's Mods panel.
class GameCard : Flat
{
    public Game Game; public bool Picked;
    public GameCard(Game g) { Game = g; Cursor = Cursors.Hand; }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        var r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        using (var path = Ui.Round(r, Ui.S(12)))
        {
            if (Picked)
                using (var b = new LinearGradientBrush(r, Color.FromArgb(12, 84, 118), Color.FromArgb(8, 50, 76), 90f)) g.FillPath(b, path);
            else
                using (var b = new SolidBrush(hot ? Color.FromArgb(12, 32, 52) : Ui.Card)) g.FillPath(b, path);
            using (var pen = new Pen(Picked ? Ui.Cyan : (hot ? Ui.Dim : Ui.Line), Ui.Scale * (Picked ? 1.5f : 1f))) g.DrawPath(pen, path);
        }
        float d = Ui.S(18);
        var dot = new RectangleF(Ui.S(16), (Height - d) / 2f, d, d);
        using (var pen = new Pen(Picked ? Ui.CyanHot : Ui.Dim, Ui.Scale * 2f)) g.DrawEllipse(pen, dot);
        if (Picked) using (var b = new SolidBrush(Ui.CyanHot)) g.FillEllipse(b, RectangleF.Inflate(dot, -Ui.S(5), -Ui.S(5)));

        string chip = Game.Loader == "" ? "No mod loader yet" : "Mod loader " + Game.Loader;
        Size cs;
        using (var cf = Ui.F(8.5f))
        {
            cs = TextRenderer.MeasureText(chip, cf);
            var cr = new RectangleF(Width - cs.Width - Ui.S(30), Ui.S(10), cs.Width + Ui.S(16), Ui.S(24));
            using (var path = Ui.Round(cr, cr.Height / 2f))
            using (var pen = new Pen(Game.Loader == "" ? Ui.Line : Ui.Cyan, Ui.Scale)) g.DrawPath(pen, path);
            Words(g, chip, cf, Game.Loader == "" ? Ui.Dim : Ui.CyanHot, Rectangle.Round(cr), TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
        }
        int x = Ui.S(48);
        using (var tf = Ui.FB(11.5f))
            Words(g, "Groove" + (Game.GameVersion == "" ? "" : " " + Game.GameVersion), tf, Ui.Text, new Rectangle(x, Ui.S(8), Width - x - cs.Width - Ui.S(44), Ui.S(26)), TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
        using (var pf = Ui.F(8.5f))
            Words(g, Game.Dir, pf, Ui.Dim, new Rectangle(x, Ui.S(35), Width - x - Ui.S(14), Ui.S(20)), TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.PathEllipsis);
    }
}

class Spinner : Flat
{
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    readonly Stopwatch clock = Stopwatch.StartNew();
    public Spinner() { timer.Interval = 16; timer.Tick += delegate { Invalidate(); }; timer.Start(); }
    protected override void Dispose(bool disposing) { if (disposing) timer.Dispose(); base.Dispose(disposing); }
    protected override void OnPaint(PaintEventArgs e)
    {
        Ui.Smooth(e.Graphics);
        Ui.Ring(e.Graphics, new RectangleF(0, 0, Width - 1, Height - 1), (float)(clock.Elapsed.TotalSeconds * 0.9 % 1.0), Ui.CyanHot);
    }
}

/// One line of the progress list. State 0 waiting, 1 working (the ring), 2 done, 3 failed, 4 skipped.
class StepRow : Flat
{
    public int State;
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    readonly Stopwatch clock = Stopwatch.StartNew();
    public StepRow(string text) { Text = text; Font = Ui.F(10.5f); timer.Interval = 16; timer.Tick += delegate { if (State == 1) Invalidate(); }; timer.Start(); }
    protected override void Dispose(bool disposing) { if (disposing) timer.Dispose(); base.Dispose(disposing); }
    public void Set(int state) { State = state; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        float d = Ui.S(20);
        var box = new RectangleF(1, (Height - d) / 2f, d, d);
        if (State == 0 || State == 4)
            using (var pen = new Pen(Ui.Line, Ui.Scale * 2f)) g.DrawEllipse(pen, RectangleF.Inflate(box, -Ui.S(2), -Ui.S(2)));
        else if (State == 1)
            Ui.Ring(g, box, (float)(clock.Elapsed.TotalSeconds * 0.9 % 1.0), Ui.CyanHot);
        else
        {
            using (var b = new SolidBrush(State == 2 ? Ui.Cyan : Ui.Red)) g.FillEllipse(b, box);
            using (var pen = new Pen(Ui.Ink, Ui.Scale * 2.2f))
            {
                pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round;
                if (State == 2)
                    g.DrawLines(pen, new[] { new PointF(box.X + d * 0.27f, box.Y + d * 0.53f), new PointF(box.X + d * 0.44f, box.Y + d * 0.69f), new PointF(box.X + d * 0.74f, box.Y + d * 0.33f) });
                else
                {
                    g.DrawLine(pen, box.X + d * 0.33f, box.Y + d * 0.33f, box.X + d * 0.67f, box.Y + d * 0.67f);
                    g.DrawLine(pen, box.X + d * 0.67f, box.Y + d * 0.33f, box.X + d * 0.33f, box.Y + d * 0.67f);
                }
            }
        }
        Color c = State == 0 || State == 4 ? Ui.Dim : (State == 3 ? Ui.Red : Ui.Text);
        using (var f = State == 1 ? Ui.FB(10.5f) : Ui.F(10.5f))
            Words(g, Text, f, c, new Rectangle((int)d + Ui.S(14), 0, Width - (int)d - Ui.S(14), Height), TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
    }
}

/// The left side: the night-ride picture fading into the window, with the name over it.
class Banner : Flat
{
    readonly Image picture;
    public Banner() { try { picture = Image.FromStream(Engine.Res("banner.jpg")); } catch (Exception) { } }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        if (picture != null)
        {
            float k = Math.Max(Width / (float)picture.Width, Height / (float)picture.Height);
            float w = picture.Width * k, h = picture.Height * k;
            g.DrawImage(picture, (Width - w) / 2f, (Height - h) / 2f, w, h);
        }
        var low = new Rectangle(0, Height / 3, Width, Height - Height / 3 + 1);
        using (var b = new LinearGradientBrush(Rectangle.Inflate(low, 0, 2), Color.FromArgb(0, Ui.Ink), Color.FromArgb(245, Ui.Ink), 90f)) g.FillRectangle(b, low);
        var edge = new Rectangle(Width - Ui.S(120), 0, Ui.S(121), Height);
        using (var b = new LinearGradientBrush(Rectangle.Inflate(edge, 2, 0), Color.FromArgb(0, Ui.Ink), Ui.Ink, 0f)) g.FillRectangle(b, edge);
        int x = Ui.S(26);
        using (var f = Ui.FB(9f))
        {
            // GROOVE, letter-spaced.
            int cx = x;
            foreach (char ch in "GROOVE")
            {
                Words(g, ch.ToString(), f, Ui.CyanHot, new Rectangle(cx, Height - Ui.S(124), Ui.S(30), Ui.S(20)), TextFormatFlags.Left | TextFormatFlags.NoPadding);
                cx += TextRenderer.MeasureText(g, ch.ToString(), f, Size.Empty, TextFormatFlags.NoPadding).Width + Ui.S(5);
            }
        }
        using (var f = Ui.FB(21f))
            Words(g, "Mod Loader", f, Color.White, new Rectangle(x - Ui.S(2), Height - Ui.S(106), Width - x, Ui.S(48)), TextFormatFlags.Left | TextFormatFlags.NoPadding);
        using (var f = Ui.F(9f))
            Words(g, "Version " + Engine.Version, f, Ui.Dim, new Rectangle(x, Height - Ui.S(52), Width - x, Ui.S(20)), TextFormatFlags.Left | TextFormatFlags.NoPadding);
    }
}

// ---- The window --------------------------------------------------------------

class SetupForm : Form
{
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    const int X0 = 304, W0 = 444;      // the right-hand column
    readonly List<Control> page = new List<Control>();
    readonly Label title = new Label(), sub = new Label();
    readonly Btn main = new Btn("Install", 0), second = new Btn("Browse...", 1);
    Action onMain, onSecond;
    List<Game> games = new List<Game>();
    int picked;
    bool removing;
    readonly string given;
    bool examples = true, removeMods;
    public bool NoScan;
    public string Auto;   // a self-test: press the main button on every page, save a picture of the last one here

    public SetupForm(bool uninstall, string given)
    {
        removing = uninstall; this.given = given;
        Text = "Groove Mod Loader Setup";
        ClientSize = new Size(Ui.S(780), Ui.S(480));
        FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Ui.Ink; ForeColor = Ui.Text; Font = Ui.F(10f);
        AutoScaleMode = AutoScaleMode.None;
        try { Icon = new Icon(Engine.Res("setup.ico")); } catch (Exception) { }

        var banner = new Banner(); banner.Bounds = Ui.R(0, 0, 276, 480); Controls.Add(banner);
        title.Bounds = Ui.R(X0 - 4, 30, W0, 42); title.Font = Ui.FB(18f); title.ForeColor = Color.White; title.BackColor = Ui.Ink; Controls.Add(title);
        sub.Bounds = Ui.R(X0, 76, W0, 44); sub.Font = Ui.F(10f); sub.ForeColor = Ui.Dim; sub.BackColor = Ui.Ink; sub.UseMnemonic = false; Controls.Add(sub);
        main.Bounds = Ui.R(X0 + W0 - 136, 420, 136, 38); main.Click += delegate { if (onMain != null) onMain(); }; Controls.Add(main);
        second.Bounds = Ui.R(X0 + W0 - 136 - 12 - 116, 420, 116, 38); second.Click += delegate { if (onSecond != null) onSecond(); }; Controls.Add(second);
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        try { int on = 1; DwmSetWindowAttribute(Handle, 20, ref on, 4); } catch (Exception) { }   // a dark title bar
    }

    protected override void OnShown(EventArgs e) { base.OnShown(e); if (!NoScan) PageScan(); }

    void Clear()
    {
        foreach (var c in page) { Controls.Remove(c); c.Dispose(); }
        page.Clear();
    }
    T Put<T>(T c, int x, int y, int w, int h) where T : Control { c.Bounds = Ui.R(x, y, w, h); page.Add(c); Controls.Add(c); return c; }
    Label Words(string text, int y, int h, Color c, float pt)
    {
        var l = new Label(); l.Text = text; l.ForeColor = c; l.BackColor = Ui.Ink; l.Font = Ui.F(pt); l.UseMnemonic = false;
        return Put(l, X0, y, W0, h);
    }
    void Buttons(string mainText, Action m, string secondText, Action s)
    {
        main.Visible = mainText != null; main.Text = mainText ?? ""; onMain = m;
        second.Visible = secondText != null; second.Text = secondText ?? ""; onSecond = s;
    }

    // -- Page: looking for the game
    public void PageScan()
    {
        Clear();
        title.Text = "Looking for Groove";
        sub.Text = "Checking this computer for the game...";
        Buttons(null, null, null, null);
        Put(new Spinner(), X0 + W0 / 2 - 28, 190, 56, 56);
        var t = new Thread(delegate ()
        {
            var clock = Stopwatch.StartNew();
            var found = Engine.Scan(given);
            if (clock.ElapsedMilliseconds < 900) Thread.Sleep(900 - (int)clock.ElapsedMilliseconds);
            try { BeginInvoke((Action)delegate { games = found; PageChoose(); }); } catch (Exception) { }
        });
        t.IsBackground = true; t.Start();
    }

    // -- Page: which game
    public void PageChoose()
    {
        Clear();
        var shown = new List<Game>();
        foreach (var g in games) if (!removing || g.Loader != "") shown.Add(g);
        if (shown.Count == 0)
        {
            title.Text = removing ? "Nothing to remove" : "Where is Groove?";
            sub.Text = removing ? "No Groove on this computer has the mod loader in it. Press Browse if the game is somewhere unusual."
                : "The game was not found. Press Browse and pick the folder that has Groove.exe in it.";
            if (!removing) Words("No game yet? Install Groove first, then run this again.", 130, 44, Ui.Dim, 10f);
            Buttons("Browse...", Browse, "Close", Close);
            return;
        }
        if (picked >= shown.Count) picked = 0;
        title.Text = removing ? "Remove the mod loader" : (shown.Count == 1 ? "Found Groove" : "Found Groove " + shown.Count + " times");
        sub.Text = removing ? "The game goes back to exactly how it was." : (shown.Count == 1 ? "The mod loader goes into this game. It changes no game file." : "Pick the game to add mods to. It changes no game file.");
        var cards = new List<GameCard>();
        Check ex = null; Btn remove = null;
        Action refresh = null;
        for (int i = 0; i < shown.Count && i < 3; i++)
        {
            int index = i;
            var card = Put(new GameCard(shown[i]), X0, 128 + i * 72, W0, 64);
            card.Click += delegate { picked = index; refresh(); };
            cards.Add(card);
        }
        int y = 128 + cards.Count * 72 + 6;
        if (removing)
        {
            ex = Put(new Check("Also delete my mods folder and every mod in it", removeMods), X0, y, W0, 30);
            ex.Click += delegate { removeMods = ex.Checked; };
        }
        else
        {
            ex = Put(new Check("Add the example mods: Horse, Night Ride, Robot and Steering Wheel", examples), X0, y, W0, 30);
            ex.Click += delegate { examples = ex.Checked; };
            remove = Put(new Btn("Remove the mod loader from this game", 2), X0, y + 36, 300, 26);
            remove.Click += delegate { removing = true; PageWork(shown[picked]); };
        }
        refresh = delegate
        {
            for (int i = 0; i < cards.Count; i++) { cards[i].Picked = i == picked; cards[i].Invalidate(); }
            var g = shown[picked];
            if (removing) main.Text = "Remove";
            else
            {
                main.Text = g.Loader == "" ? "Install" : (g.Loader == Engine.Version ? "Reinstall" : "Update");
                remove.Visible = g.Loader != "";
            }
        };
        Buttons("Install", delegate { PageWork(shown[picked]); }, "Browse...", Browse);
        refresh();
        if (Auto != null) BeginInvoke((Action)delegate { onMain(); });
    }

    void Browse()
    {
        using (var dlg = new FolderBrowserDialog())
        {
            dlg.Description = "Pick the Groove game folder (the one with Groove.exe in it)";
            dlg.ShowNewFolderButton = false;
            if (dlg.ShowDialog(this) != DialogResult.OK) return;
            if (!Engine.IsGroove(dlg.SelectedPath, false))
            {
                MessageBox.Show(this, "That folder has no Groove.exe in it. Pick the folder Groove is installed in.", "Groove Mod Loader", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            var g = Engine.Describe(dlg.SelectedPath);
            games.RemoveAll(delegate (Game o) { return string.Equals(o.Dir, g.Dir, StringComparison.OrdinalIgnoreCase); });
            games.Insert(0, g); picked = 0;
            if (removing && g.Loader == "")
                MessageBox.Show(this, "That Groove has no mod loader in it, so there is nothing to remove.", "Groove Mod Loader", MessageBoxButtons.OK, MessageBoxIcon.Information);
            PageChoose();
        }
    }

    // -- Page: doing it
    StepRow[] rows;
    public void PageWork(Game g)
    {
        Clear();
        bool rem = removing, withExamples = examples, dropMods = removeMods;
        title.Text = rem ? "Removing..." : (g.Loader == "" ? "Installing..." : "Updating...");
        sub.Text = g.Dir;
        Buttons(null, null, null, null);
        string[] names = rem ? Engine.RemoveSteps : Engine.InstallSteps;
        rows = new StepRow[names.Length];
        for (int i = 0; i < names.Length; i++)
        {
            string text = names[i];
            if (rem && i == 3) text = dropMods ? "Delete the mods folder" : "Keep the mods folder";
            if (!rem && i == 3 && !withExamples) text = "Update the example mods you have";
            rows[i] = Put(new StepRow(text), X0, 136 + i * 40, W0, 32);
        }
        var t = new Thread(delegate ()
        {
            int at = 0;
            Action<int> step = delegate (int i)
            {
                at = i;
                try { Invoke((Action)delegate { for (int j = 0; j < rows.Length; j++) rows[j].Set(j < i ? 2 : (j == i ? 1 : 0)); }); } catch (Exception) { }
                Thread.Sleep(380);
            };
            try
            {
                if (rem) Engine.Uninstall(g.Dir, dropMods, step); else Engine.Install(g.Dir, withExamples, step);
                Thread.Sleep(380);
                try { BeginInvoke((Action)delegate { PageDone(g, rem, withExamples, dropMods); }); } catch (Exception) { }
            }
            catch (Exception ex)
            {
                string why = ex is UnauthorizedAccessException ? "Windows would not let me change that folder. Close Groove if it is open, then try again." : ex.Message;
                try { BeginInvoke((Action)delegate { rows[at].Set(3); PageError(g, why); }); } catch (Exception) { }
            }
        });
        t.IsBackground = true; t.Start();
    }

    void PageError(Game g, string why)
    {
        title.Text = "That did not work";
        Words(why, 344, 60, Ui.Red, 10f);
        Buttons("Try again", delegate { PageWork(g); }, "Close", Close);
    }

    // -- Page: done
    public void PageDone(Game g, bool rem, bool withExamples, bool dropMods)
    {
        Clear();
        title.Text = rem ? "Removed" : "All done!";
        sub.Text = rem ? "Groove is back to normal." : "Mod loader " + Engine.Version + " is in your game.";
        string exe = Path.Combine(g.Dir, "Groove.exe");
        Check start = null;
        if (rem)
        {
            Put(new StepRow("The game opens the normal way again") { State = 2 }, X0, 136, W0, 32);
            Put(new StepRow(dropMods ? "Your mods were deleted" : "Your mods are kept, in the game's mods folder") { State = 2 }, X0, 176, W0, 32);
            Engine.RemoveOwnCopyLater();
        }
        else
        {
            Put(new StepRow("Start Groove and press MODS on the home screen") { State = 2 }, X0, 136, W0, 32);
            Put(new StepRow(withExamples ? "Try the Horse, the Robot and the Night Ride splash screens" : "No new example mods were added") { State = withExamples ? 2 : 4 }, X0, 176, W0, 32);
            Put(new StepRow("More mods: drop each mod's .zip in the mods folder") { State = 2 }, X0, 216, W0, 32);
            var open = Put(new Btn("Open the mods folder", 2), X0 + 34, 250, 200, 26);
            open.Click += delegate { try { Process.Start(Path.Combine(g.Dir, "mods")); } catch (Exception) { } };
            if (NoScan || (File.Exists(exe) && Process.GetProcessesByName("Groove").Length == 0))
                start = Put(new Check("Start Groove now", true), X0, 330, W0, 30);
        }
        Buttons("Finish", delegate
        {
            if (start != null && start.Checked)
                try { var psi = new ProcessStartInfo(exe); psi.WorkingDirectory = g.Dir; Process.Start(psi); } catch (Exception) { }
            Close();
        }, null, null);
        if (Auto != null)
        {
            if (start != null) start.Checked = false;
            Application.DoEvents();
            using (var bmp = new Bitmap(ClientSize.Width, ClientSize.Height))
            {
                DrawToBitmap(bmp, new Rectangle(Point.Empty, ClientSize));
                bmp.Save(Auto);
            }
            BeginInvoke((Action)delegate { onMain(); });
        }
    }

    /// Pictures of every page, for the docs and for checking the look. Nothing is installed.
    public void Shots(string dir)
    {
        Directory.CreateDirectory(dir);
        var a = new Game(); a.Dir = @"C:\Users\You\AppData\Local\Programs\Groove"; a.GameVersion = "0.0.11"; a.Loader = "1.2.0";
        var b = new Game(); b.Dir = @"D:\Games\Groove-windows"; b.GameVersion = "0.0.10";
        Action<string> snap = delegate (string name)
        {
            Application.DoEvents();
            using (var bmp = new Bitmap(ClientSize.Width, ClientSize.Height))
            {
                DrawToBitmap(bmp, new Rectangle(Point.Empty, ClientSize));
                bmp.Save(Path.Combine(dir, name + ".png"));
            }
        };
        games = new List<Game>(); PageChoose(); snap("1-not-found");
        games = new List<Game> { a, b }; PageChoose(); snap("2-choose");
        games = new List<Game> { b }; PageChoose(); snap("3-choose-one");
        Clear(); title.Text = "Installing..."; sub.Text = b.Dir; Buttons(null, null, null, null);
        for (int i = 0; i < Engine.InstallSteps.Length; i++) Put(new StepRow(Engine.InstallSteps[i]) { State = i < 2 ? 2 : (i == 2 ? 1 : 0) }, X0, 136 + i * 40, W0, 32);
        snap("4-installing");
        PageDone(a, false, true, false); snap("5-done");
        removing = true; games = new List<Game> { a }; PageChoose(); snap("6-remove");
    }
}

static class Program
{
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    static string Arg(string[] args, string name)
    {
        int i = Array.IndexOf(args, name);
        return i >= 0 && i + 1 < args.Length ? args[i + 1] : null;
    }

    [STAThread]
    static int Main(string[] args)
    {
        bool uninstall = Array.IndexOf(args, "--uninstall") >= 0;
        string game = Arg(args, "--game");
        if (Array.IndexOf(args, "--silent") >= 0)
        {
            string log = Arg(args, "--log");
            try
            {
                if (game == null || !Engine.IsGroove(game, false)) throw new Exception("--game must be the Groove folder.");
                game = Path.GetFullPath(game).TrimEnd('\\');
                Action<int> quiet = delegate (int i) { };
                if (uninstall) Engine.Uninstall(game, Array.IndexOf(args, "--remove-mods") >= 0, quiet);
                else Engine.Install(game, Array.IndexOf(args, "--no-examples") < 0, quiet);
                if (uninstall) Engine.RemoveOwnCopyLater();
                if (log != null) File.WriteAllText(log, "ok " + Engine.Version);
                return 0;
            }
            catch (Exception ex)
            {
                if (log != null) File.WriteAllText(log, "failed: " + ex.Message);
                return 1;
            }
        }
        try { SetProcessDPIAware(); } catch (Exception) { }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        using (var g = Graphics.FromHwnd(IntPtr.Zero)) Ui.Scale = g.DpiX / 96f;
        string shots = Arg(args, "--shots");
        if (shots != null)
        {
            using (var f = new SetupForm(false, null))
            {
                f.NoScan = true; f.FormBorderStyle = FormBorderStyle.None; f.ShowInTaskbar = false;
                f.StartPosition = FormStartPosition.Manual; f.Location = new Point(-32000, -32000);
                f.Show(); f.Shots(shots);
            }
            return 0;
        }
        var form = new SetupForm(uninstall, game);
        form.Auto = Arg(args, "--auto");
        Application.Run(form);
        return 0;
    }
}
