# SkyCraft 1.1.0 : la barre Ctrl+Espace qui fait cliquer et taper une IA sur ton PC Windows
# (alternative gratuite et open source a OpenAI Skydive).
# https://github.com/AlanECE/skycraft (MIT) - moteur : Freefall https://github.com/walidboulanouar/freefall (MIT)
#  - Ctrl+Espace n'importe ou, tu tapes (ou dictes) ta tache, Tab = mode AUTO / MANUEL, Entree = go.
#  - Memoire : chaque conversation garde ce qui a deja ete fait ; la tache suivante reprend la ou l'agent
#    s'est arrete. « + Nouvelle » repart de zero, « Historique » rouvre une ancienne conversation.
#  - La poignee en bas au centre deplace la barre (le bandeau aussi) ; la position est retenue.
#  - Rouage : fournisseur (OpenRouter / Anthropic / OpenAI avec une cle API, modele LOCAL gratuit avec Ollama,
#    ou compte Ollama pour les modeles cloud), cle API (chiffree par Windows, DPAPI), modele.
#  - Modele local : SkyCraft analyse ta carte graphique et te conseille les modeles qui tiennent dedans.
#  - Bouton « ? » : comment ca marche + la liste des modeles installes, avec un bouton Supprimer.
#  - L'agent tourne SANS terminal ; un bandeau (qui ne prend jamais le focus) montre ce qu'il fait + les tokens.
#  - MANUEL : quand il demande, Entree = oui, N = non (aucun clic : la souris l'interromprait).
#  - Ctrl+Espace pendant qu'il travaille = l'arreter. Echap deux fois marche aussi.
# Reglages : %LOCALAPPDATA%\SkyCraft (modele.txt, mode.txt, consignes.txt, tokens.txt, conversations\, runs\, fonts\).
# Cles : %APPDATA%\SkyCraft (chiffrees pour ton compte Windows). Police : Figtree (SIL OFL 1.1).
$ErrorActionPreference = 'Stop'
$mutex = New-Object System.Threading.Mutex($false, 'Local\SkyCraftCtrlEspace')
if (-not $mutex.WaitOne(0)) { exit }
$ici = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing, System.Security, System.Web.Extensions
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing, System.Security, System.Web.Extensions -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Globalization;
using System.IO;
using System.Net;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

public static class Ui {
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);
    public static readonly Color Fond = Color.FromArgb(16, 15, 21);
    public static readonly Color FondHaut = Color.FromArgb(30, 27, 44);
    public static readonly Color Champ = Color.FromArgb(29, 28, 38);
    public static readonly Color Bord = Color.FromArgb(54, 52, 68);
    public static readonly Color Texte = Color.FromArgb(240, 239, 247);
    public static readonly Color Gris = Color.FromArgb(146, 144, 164);
    public static readonly Color Vert = Color.FromArgb(124, 224, 160);
    public static readonly Color Orange = Color.FromArgb(255, 200, 90);
    public static readonly Color Rouge = Color.FromArgb(255, 128, 140);
    public static readonly Color Violet = Color.FromArgb(150, 130, 255);
    public static readonly Color Rose = Color.FromArgb(255, 110, 200);
    // On arrondit nous-memes (rayon plus genereux que celui de Windows 11) : Windows ne doit pas rajouter les siens.
    public static void SansCoinsWindows(Form f) {
        try { int v = 1; DwmSetWindowAttribute(f.Handle, 33, ref v, 4);
              int dark = 1; DwmSetWindowAttribute(f.Handle, 20, ref dark, 4); } catch { }
    }
    public static GraphicsPath Rond(Rectangle r, int rad) {
        GraphicsPath p = new GraphicsPath(); int d = Math.Max(2, rad * 2);
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
    public static string Court(long n) {
        if (n >= 1000000) return (n / 1000000.0).ToString("0.0") + " M";
        if (n >= 1000) return (n / 1000.0).ToString("0.0") + " k";
        return n.ToString();
    }
    public static string Go(double go) { return go.ToString(go < 10 ? "0.0" : "0", CultureInfo.GetCultureInfo("fr-FR")) + " Go"; }
    public static Label Etiq(Control parent, string t, int x, int y, Font f, Color c) {
        Label l = new Label(); l.Text = t; l.Font = f; l.ForeColor = c; l.BackColor = Color.Transparent;
        l.Location = new Point(x, y); l.AutoSize = true; parent.Controls.Add(l); return l;
    }
    public static Label Paragraphe(Control parent, string t, int x, int y, int largeur, Font f, Color c) {
        Label l = new Label(); l.Text = t; l.Font = f; l.ForeColor = c; l.BackColor = Color.Transparent; l.Location = new Point(x, y);
        l.MaximumSize = new Size(largeur, 0); l.AutoSize = true; parent.Controls.Add(l); return l;
    }
    [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] static extern int SetWindowTheme(IntPtr h, string app, string id);
    public static void Sombre(Control c) { try { c.HandleCreated += delegate { SetWindowTheme(c.Handle, "DarkMode_Explorer", null); }; if (c.IsHandleCreated) SetWindowTheme(c.Handle, "DarkMode_Explorer", null); } catch { } }
    public static Point SousOuCentre(Form f, Form parent) {
        Rectangle wa = Screen.FromControl(parent).WorkingArea;
        int x = parent.Left + (parent.Width - f.Width) / 2, y = parent.Bottom + 12;
        if (y + f.Height > wa.Bottom - 10) y = Math.Max(wa.Top + 10, wa.Bottom - f.Height - 10);
        return new Point(Math.Max(wa.Left + 10, Math.Min(x, wa.Right - f.Width - 10)), y);
    }
}

// La police de SkyCraft : Figtree (celle de FreeFlow), chargee depuis le dossier fonts\ ; Segoe UI sinon.
public static class Police {
    [DllImport("gdi32.dll")] static extern IntPtr AddFontMemResourceEx(IntPtr pb, uint cb, IntPtr pdv, ref uint pcFonts);
    static PrivateFontCollection pfc = new PrivateFontCollection();
    static FontFamily reg, med, semi;
    public static void Charger(params string[] dossiers) {
        foreach (string d in dossiers) {
            if (string.IsNullOrEmpty(d) || !Directory.Exists(d)) continue;
            foreach (string n in new string[] { "Figtree-Regular.ttf", "Figtree-Medium.ttf", "Figtree-SemiBold.ttf", "Figtree-Bold.ttf" }) {
                string p = Path.Combine(d, n); if (!File.Exists(p)) continue;
                try {
                    byte[] b = File.ReadAllBytes(p); IntPtr m = Marshal.AllocCoTaskMem(b.Length); Marshal.Copy(b, 0, m, b.Length);
                    pfc.AddMemoryFont(m, b.Length); uint c = 0; AddFontMemResourceEx(m, (uint)b.Length, IntPtr.Zero, ref c);   // GDI aussi (TextRenderer)
                } catch { }
            }
            if (pfc.Families.Length > 0) break;
        }
        foreach (FontFamily f in pfc.Families) {
            string n = f.Name.ToLower();
            if (n.Contains("semibold")) semi = f; else if (n.Contains("medium")) med = f; else if (n == "figtree") reg = f;
        }
    }
    public static Font F(float t) { return reg != null ? new Font(reg, t) : new Font("Segoe UI", t); }
    public static Font Moyen(float t) { return med != null ? new Font(med, t) : F(t); }
    public static Font Demi(float t) { return semi != null ? new Font(semi, t) : new Font("Segoe UI Semibold", t); }
    public static Font Gras(float t) { return reg != null ? new Font(reg, t, FontStyle.Bold) : new Font("Segoe UI", t, FontStyle.Bold); }
}

// Pastille / bouton arrondi peint a la main (survol + desactive).
public class Pastille : Control {
    public Color Remplissage = Ui.Champ, Contour = Ui.Bord, Survol = Color.Empty; public int Rayon = 12; bool dessus;
    public Pastille() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; ForeColor = Ui.Texte; Font = Police.Demi(9.5f); }
    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); dessus = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); dessus = false; Invalidate(); }
    protected override void OnEnabledChanged(EventArgs e) { base.OnEnabledChanged(e); Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        Color fond = Remplissage;
        if (dessus && Enabled && Cursor == Cursors.Hand) fond = Survol != Color.Empty ? Survol : ControlPaint.Light(Remplissage, 0.25f);
        using (GraphicsPath p = Ui.Rond(r, Math.Min(Rayon, Height / 2))) {
            using (SolidBrush b = new SolidBrush(fond)) e.Graphics.FillPath(b, p);
            using (Pen pen = new Pen(Contour)) e.Graphics.DrawPath(pen, p);
        }
        TextRenderer.DrawText(e.Graphics, Text, Font, r, Enabled ? ForeColor : Ui.Gris, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding);
    }
    protected override void OnTextChanged(EventArgs e) { base.OnTextChanged(e); Invalidate(); }
}

public class PanneauRond : Panel {
    public Color Remplissage = Ui.Champ, Contour = Ui.Bord; public int Rayon = 14; public float Epaisseur = 1f;
    public PanneauRond() { DoubleBuffered = true; ResizeRedraw = true; BackColor = Color.Transparent; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = Ui.Rond(r, Rayon)) {
            using (SolidBrush b = new SolidBrush(Remplissage)) e.Graphics.FillPath(b, p);
            using (Pen pen = new Pen(Contour, Epaisseur)) e.Graphics.DrawPath(pen, p);
        }
    }
}

public class HotkeyWin : NativeWindow {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
    public event Action<int> Pressed;
    public HotkeyWin() { CreateHandle(new CreateParams()); }
    public bool Register(int id, uint mods, uint vk) { return RegisterHotKey(Handle, id, mods | 0x4000, vk); }
    public void Unregister(int id) { UnregisterHotKey(Handle, id); }
    protected override void WndProc(ref Message m) {
        if (m.Msg == 0x0312 && Pressed != null) Pressed(m.WParam.ToInt32());
        base.WndProc(ref m);
    }
}

// Fenetre sans bord, coins bien arrondis, fond en degrade et liseré violet -> rose.
public class FenetreRonde : Form {
    public int RayonFenetre = 18;
    public FenetreRonde() { FormBorderStyle = FormBorderStyle.None; BackColor = Ui.Fond; StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false; TopMost = true; DoubleBuffered = true; Font = Police.F(9.5f); }
    protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); Ui.SansCoinsWindows(this); Decouper(); }
    protected override void OnResize(EventArgs e) { base.OnResize(e); Decouper(); Invalidate(); }
    void Decouper() {
        if (Width <= 0 || Height <= 0) return;
        using (GraphicsPath p = Ui.Rond(new Rectangle(0, 0, Width, Height), RayonFenetre)) Region = new Region(p);
    }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        using (LinearGradientBrush b = new LinearGradientBrush(new Rectangle(0, 0, Width, Math.Max(1, Height)), Ui.FondHaut, Ui.Fond, 90f)) g.FillRectangle(b, ClientRectangle);
        Rectangle r = new Rectangle(1, 1, Width - 3, Height - 3);
        using (GraphicsPath p = Ui.Rond(r, RayonFenetre - 1))
        using (LinearGradientBrush lb = new LinearGradientBrush(new Rectangle(0, 0, Math.Max(1, Width), Math.Max(1, Height)), Color.FromArgb(170, 150, 130, 255), Color.FromArgb(120, 255, 110, 200), 20f))
        using (Pen pen = new Pen(lb, 1.6f)) g.DrawPath(pen, p);
    }
    // Deplacer la fenetre en la tirant par le fond.
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);
    public event Action Deplace;
    // Glisser la fenetre (bloque jusqu'au relachement de la souris), puis prevenir pour retenir la position.
    public void Glisser() { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); if (Deplace != null) Deplace(); }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); if (e.Button == MouseButtons.Left) Glisser(); }
    public Pastille BoutonFermer() {
        Pastille x = new Pastille(); x.Text = "✕"; x.Font = new Font("Segoe UI Symbol", 11); x.Size = new Size(36, 30); x.Location = new Point(Width - 56, 14);
        x.Remplissage = Color.FromArgb(44, 26, 32); x.Contour = Color.FromArgb(92, 46, 56); x.ForeColor = Ui.Rouge; x.Cursor = Cursors.Hand;
        x.Click += delegate { Close(); }; Controls.Add(x); return x;
    }
}

// Poignee de glisser-deposer (en bas au centre) : on attrape, on deplace, la position est retenue.
public class Poignee : Control {
    public Poignee() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; Size = new Size(70, 14); Cursor = Cursors.SizeAll; }
    bool survol;
    protected override void OnMouseEnter(EventArgs e) { survol = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { survol = false; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        using (GraphicsPath p = Ui.Rond(new Rectangle(8, 4, Width - 17, 6), 3))
        using (SolidBrush b = new SolidBrush(survol ? Ui.Violet : Color.FromArgb(84, 80, 104))) e.Graphics.FillPath(b, p);
    }
    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        FenetreRonde f = FindForm() as FenetreRonde;
        if (e.Button == MouseButtons.Left && f != null) f.Glisser();
    }
}

// Bandeau d'etat : toujours devant, ne prend jamais le focus.
public class Bandeau : FenetreRonde {
    public Label L1, L2, L3;
    public Bandeau() {
        Size = new Size(800, 90); Opacity = 0.97;
        Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Location = new Point(wa.X + (wa.Width - Width) / 2, wa.Bottom - Height - 24);
        L1 = Ui.Etiq(this, "", 20, 12, Police.F(9), Ui.Gris); L1.AutoSize = false; L1.Size = new Size(480, 18);
        L3 = Ui.Etiq(this, "", 420, 12, Police.Demi(9), Ui.Violet); L3.AutoSize = false; L3.Size = new Size(326, 18); L3.TextAlign = ContentAlignment.TopRight;
        L2 = Ui.Etiq(this, "", 20, 34, Police.Demi(13), Ui.Texte); L2.AutoSize = false; L2.Size = new Size(760, 30); L2.AutoEllipsis = true;
        Croix = Ui.Etiq(this, "✕", Width - 40, 8, new Font("Segoe UI Symbol", 11), Ui.Rouge); Croix.AutoSize = false;
        Croix.Size = new Size(28, 24); Croix.TextAlign = ContentAlignment.MiddleCenter; Croix.Cursor = Cursors.Hand;
        Poignee g = new Poignee(); g.Location = new Point((Width - g.Width) / 2, 72); Controls.Add(g);
    }
    public Label Croix;
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams {
        get { CreateParams cp = base.CreateParams; cp.ExStyle |= 0x08000000 | 0x00000008 | 0x00000080; return cp; }
    }
}

public static class Reglages {
    public static string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SkyCraft");
    static string CleDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SkyCraft");
    static string AncienneCleDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FreefallBarre");
    // Reprend les reglages de l'ancienne version (freefall-windows) au premier lancement.
    public static void Migrer() {
        Directory.CreateDirectory(Dir);
        string vieux = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "FreefallWindows");
        foreach (string n in new string[] { "modele.txt", "mode.txt", "tokens.txt" }) {
            string a = Path.Combine(vieux, n), b = Path.Combine(Dir, n);
            try { if (File.Exists(a) && !File.Exists(b)) File.Copy(a, b); } catch { }
        }
    }
    public static Point? LirePos(string nom) {
        try {
            string[] p = File.ReadAllText(Path.Combine(Dir, "position-" + nom + ".txt")).Trim().Split(' ');
            Point pt = new Point(int.Parse(p[0]), int.Parse(p[1]));
            foreach (Screen sc in Screen.AllScreens) if (sc.WorkingArea.Contains(pt.X + 40, pt.Y + 20)) return pt;
        } catch { }
        return null;
    }
    public static void SauverPos(string nom, Point p) { try { File.WriteAllText(Path.Combine(Dir, "position-" + nom + ".txt"), p.X + " " + p.Y); } catch { } }
    public static readonly string[] Fournisseurs = { "anthropic", "openai", "openrouter" };
    public static readonly string[] NomsFournisseurs = { "Anthropic", "OpenAI", "OpenRouter" };
    public static readonly string[] EnvCle = { "ANTHROPIC_API_KEY", "OPENAI_API_KEY", "OPENROUTER_API_KEY" };
    public static string[] Modeles(string f) {
        if (f == "anthropic") return new string[] { "claude-haiku-5-5", "claude-sonnet-5-5", "claude-opus-5-5" };
        if (f == "openai") return new string[] { "gpt-6.1-terra", "gpt-6-luna" };
        return new string[] { "deepseek/deepseek-v4.1-flash-1214", "anthropic/claude-sonnet-5.5", "anthropic/claude-haiku-5.5", "anthropic/claude-opus-5.5", "google/gemini-3.1-flash-lite", "google/gemma-4-31b-it:free", "nvidia/nemotron-3.5-super-vl:free" };
    }
    public static bool ACle(string f) {
        if (f == "ollama") return true;   // Ollama : aucune cle (le compte Ollama passe par « ollama signin »)
        if (LireCle(f) != null) return true;
        int i = Array.IndexOf(Fournisseurs, f);
        return i >= 0 && !string.IsNullOrEmpty(Environment.GetEnvironmentVariable(EnvCle[i]));
    }
    public static string Spec() {
        string f = Path.Combine(Dir, "modele.txt");
        if (File.Exists(f)) { string m = File.ReadAllText(f).Trim(); if (m.Contains(":")) return m; }
        return "openrouter:deepseek/deepseek-v4.1-flash-1214";
    }
    public static void EcrireSpec(string s) { File.WriteAllText(Path.Combine(Dir, "modele.txt"), s); }
    public static string Fournisseur(string spec) { return spec.Substring(0, spec.IndexOf(':')); }
    public static string Modele(string spec) { return spec.Substring(spec.IndexOf(':') + 1); }
    public static bool EstCloudOllama(string spec) { return Fournisseur(spec) == "ollama" && Modele(spec).EndsWith("-cloud"); }
    public static string NomLisible(string spec) {
        string f = Fournisseur(spec), m = Modele(spec);
        if (f == "ollama") {
            ModeleOllama mo = Catalogue.Trouver(m);
            return (mo != null ? mo.Nom : m) + "  ·  " + (m.EndsWith("-cloud") ? "Compte Ollama" : "Local, gratuit");
        }
        string nom = m;
        if (m.EndsWith("deepseek-v4.1-flash-1214")) nom = "DeepSeek V4.1 Flash 1214";
        else if (m.Contains("claude-haiku-5")) nom = "Claude Haiku 5.5";
        else if (m.Contains("claude-sonnet-5")) nom = "Claude Sonnet 5.5";
        else if (m.Contains("claude-opus-5")) nom = "Claude Opus 5.5";
        else if (m == "gpt-6.1-terra") nom = "GPT-6.1 Terra";
        else if (m == "gpt-6-luna") nom = "GPT-6 Luna";
        else if (m.Contains("gemini-3.1-flash-lite")) nom = "Gemini 3.1 Flash Lite";
        else if (m == "google/gemma-4-31b-it:free") nom = "Gemma 4 31B (gratuit)";
        else if (m == "nvidia/nemotron-3.5-super-vl:free") nom = "Nemotron 3.5 Super VL (gratuit)";
        int i = Array.IndexOf(Fournisseurs, f);
        return nom + "  ·  " + (i >= 0 ? NomsFournisseurs[i] : f);
    }
    public static void SauverCle(string f, string cle) {
        Directory.CreateDirectory(CleDir);
        byte[] c = ProtectedData.Protect(Encoding.UTF8.GetBytes(cle), null, DataProtectionScope.CurrentUser);
        File.WriteAllBytes(Path.Combine(CleDir, f + ".key"), c);
    }
    public static string LireCle(string f) {
        string p = Path.Combine(CleDir, f + ".key");
        if (!File.Exists(p)) p = Path.Combine(AncienneCleDir, f + ".key");
        if (!File.Exists(p)) return null;
        try { return Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(p), null, DataProtectionScope.CurrentUser)); } catch { return null; }
    }
    public static string EtatCle(string f) {
        if (LireCle(f) != null) return "Clé enregistrée (chiffrée sur ce PC)";
        int i = Array.IndexOf(Fournisseurs, f);
        if (i >= 0 && !string.IsNullOrEmpty(Environment.GetEnvironmentVariable(EnvCle[i]))) return "Clé trouvée dans les variables d'environnement (" + EnvCle[i] + ")";
        return "Aucune clé : colle-la ci-dessus";
    }
    public static double[] LirePrix() {
        string p = Path.Combine(Dir, "tokens.txt");
        double[] t = new double[2];
        CultureInfo ci = CultureInfo.InvariantCulture;
        if (File.Exists(p)) { string[] s = File.ReadAllText(p).Trim().Split(' '); if (s.Length == 4) { double.TryParse(s[2], NumberStyles.Float, ci, out t[0]); double.TryParse(s[3], NumberStyles.Float, ci, out t[1]); } }
        return t;
    }
    public static long[] LireTokens() {
        string p = Path.Combine(Dir, "tokens.txt");
        long[] t = new long[2];
        if (File.Exists(p)) { string[] s = File.ReadAllText(p).Trim().Split(' '); if (s.Length >= 2) { long.TryParse(s[0], out t[0]); long.TryParse(s[1], out t[1]); } }
        return t;   // [derniere tache, total]
    }
    public static void EcrireTokens(long derniere, long total, double prixDerniere, double prixTotal) {
        CultureInfo ci = CultureInfo.InvariantCulture;
        File.WriteAllText(Path.Combine(Dir, "tokens.txt"), derniere + " " + total + " " + prixDerniere.ToString("R", ci) + " " + prixTotal.ToString("R", ci));
    }
}

public static class Prix {
    // [entree, sortie] en $ par token, ou null si inconnu. Ollama : 0 (local gratuit, cloud compris dans le compte).
    public static double[] Pour(string spec) {
        string f = Reglages.Fournisseur(spec), m = Reglages.Modele(spec);
        if (f == "ollama") return new double[] { 0, 0 };
        string id = f == "openrouter" ? m : f == "anthropic" ? "anthropic/" + m.Replace("-5-5", "-5.5") : "openai/" + m;
        string cache = Path.Combine(Reglages.Dir, "prix-cache.json");
        string json = null;
        try {
            if (!File.Exists(cache) || (DateTime.Now - File.GetLastWriteTime(cache)).TotalHours > 24) {
                ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
                using (WebClient wc = new WebClient()) { wc.Encoding = Encoding.UTF8; json = wc.DownloadString("https://openrouter.ai/api/v1/models"); }
                File.WriteAllText(cache, json);
            }
        } catch { }
        try { if (json == null && File.Exists(cache)) json = File.ReadAllText(cache); } catch { }
        if (json == null) return null;
        int i = json.IndexOf("\"id\":\"" + id + "\"");
        if (i < 0) return null;
        string bloc = json.Substring(i, Math.Min(6000, json.Length - i));
        Match a = Regex.Match(bloc, "\"prompt\":\"([0-9.eE-]+)\""), b = Regex.Match(bloc, "\"completion\":\"([0-9.eE-]+)\"");
        if (!a.Success || !b.Success) return null;
        CultureInfo ci = CultureInfo.InvariantCulture;
        return new double[] { double.Parse(a.Groups[1].Value, ci), double.Parse(b.Groups[1].Value, ci) };
    }
    public static string Texte(double d) {
        if (d < 0) return "prix ?";
        if (d == 0) return "0 $";
        if (d < 0.01) return "≈ " + d.ToString("0.0000") + " $";
        return "≈ " + d.ToString("0.00") + " $";
    }
    public static string TexteRun(string spec, double d) {
        if (Reglages.Fournisseur(spec) == "ollama") return Reglages.EstCloudOllama(spec) ? "compte Ollama" : "gratuit (local)";
        return Texte(d);
    }
}

// Ce que la machine peut faire tourner : carte graphique (memoire video), RAM, place libre.
public static class Machine {
    [StructLayout(LayoutKind.Sequential)]
    class MEMORYSTATUSEX { public uint dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX)); public uint dwMemoryLoad;
        public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile, ullTotalVirtual, ullAvailVirtual, ullAvailExtendedVirtual; }
    [DllImport("kernel32.dll", SetLastError = true)] [return: MarshalAs(UnmanagedType.Bool)] static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX m);
    public static string Gpu = "carte graphique non détectée"; public static double VramGo, RamGo, DisqueGo; static bool fait;
    public static void Analyser() {
        if (fait) return; fait = true;
        try { MEMORYSTATUSEX m = new MEMORYSTATUSEX(); if (GlobalMemoryStatusEx(m)) RamGo = m.ullTotalPhys / 1073741824.0; } catch { }
        try { DisqueGo = new DriveInfo(Path.GetPathRoot(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile))).AvailableFreeSpace / 1073741824.0; } catch { }
        // NVIDIA : nvidia-smi donne la vraie memoire video.
        try {
            ProcessStartInfo p = new ProcessStartInfo("nvidia-smi", "--query-gpu=name,memory.total --format=csv,noheader,nounits");
            p.UseShellExecute = false; p.CreateNoWindow = true; p.RedirectStandardOutput = true;
            Process pr = Process.Start(p); string o = pr.StandardOutput.ReadToEnd(); pr.WaitForExit(5000);
            string l = o.Split('\n')[0].Trim(); int v = l.LastIndexOf(',');
            if (v > 0) { Gpu = l.Substring(0, v).Trim(); VramGo = double.Parse(l.Substring(v + 1).Trim(), CultureInfo.InvariantCulture) / 1024.0; return; }
        } catch { }
        // AMD, Intel... : le registre (HardwareInformation.qwMemorySize), la carte qui a le plus de memoire.
        try {
            using (Microsoft.Win32.RegistryKey k = Microsoft.Win32.Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}")) {
                foreach (string sub in k.GetSubKeyNames()) {
                    if (!Regex.IsMatch(sub, "^\\d{4}$")) continue;
                    using (Microsoft.Win32.RegistryKey s = k.OpenSubKey(sub)) {
                        if (s == null) continue;
                        object q = s.GetValue("HardwareInformation.qwMemorySize"); double go = 0;
                        if (q is long) go = (long)q / 1073741824.0;
                        else if (q is byte[] && ((byte[])q).Length >= 8) go = BitConverter.ToInt64((byte[])q, 0) / 1073741824.0;
                        if (go > VramGo) { VramGo = go; Gpu = Convert.ToString(s.GetValue("DriverDesc")); }
                    }
                }
            }
        } catch { }
    }
    public static string Resume() {
        Analyser();
        return Gpu + (VramGo > 0.5 ? "  ·  " + Ui.Go(Math.Round(VramGo)) + " de mémoire vidéo" : "") + "  ·  " + Ui.Go(Math.Round(RamGo)) + " de RAM  ·  " + Ui.Go(DisqueGo) + " libres";
    }
    // 0 = recommande (tient dans la carte), 1 = possible mais lent, 2 = trop lourd
    public static int Verdict(double go) {
        Analyser();
        if (VramGo >= 2 && go <= VramGo * 0.85) return 0;
        if (go <= Math.Max(VramGo, 0) + RamGo * 0.45) return 1;
        return 2;
    }
}

public class ModeleOllama { public string Tag, Nom, Editeur, Note; public double Go; public bool Vision, Cloud; }

// Modeles open source qui VOIENT l'ecran (indispensable pour cliquer), tailles relevees sur ollama.com le 18/12/2026.
public static class Catalogue {
    static ModeleOllama M(string tag, string nom, string ed, double go, bool vision, bool cloud, string note) {
        ModeleOllama m = new ModeleOllama(); m.Tag = tag; m.Nom = nom; m.Editeur = ed; m.Go = go; m.Vision = vision; m.Cloud = cloud; m.Note = note; return m;
    }
    public static List<ModeleOllama> Locaux = new List<ModeleOllama> {
        M("gemma4:e4b", "Gemma 4 E4B", "Google", 6.6, true, false, "léger et rapide"),
        M("gemma4:12b", "Gemma 4 12B", "Google", 7.7, true, false, "le bon équilibre"),
        M("qwen3-vl:8b", "Qwen3-VL 8B", "Alibaba", 6.2, true, false, "très bon pour lire l'écran"),
        M("qwen3.5:9b", "Qwen 3.5 9B", "Alibaba", 6.6, true, false, "récent et polyvalent"),
        M("qwen3-vl:4b", "Qwen3-VL 4B", "Alibaba", 3.3, true, false, "pour les petites cartes graphiques"),
        M("gemma4:26b", "Gemma 4 26B", "Google", 16, true, false, "plus précis"),
        M("qwen3.5:27b", "Qwen 3.5 27B", "Alibaba", 17, true, false, "plus précis"),
        M("qwen3-vl:32b", "Qwen3-VL 32B", "Alibaba", 21, true, false, "le plus précis en local"),
        M("gpt-oss:20b", "GPT-OSS 20B", "OpenAI", 14, false, false, "texte seul : il ne voit pas l'écran"),
    };
    public static List<ModeleOllama> Cloud = new List<ModeleOllama> {
        M("deepseek-v4.1-flash:1214-cloud", "DeepSeek V4.1 Flash 1214", "DeepSeek", 0, true, true, "tourne chez Ollama : rien sur ta carte graphique"),
        M("gemma4:31b-cloud", "Gemma 4 31B", "Google", 0, true, true, "tourne chez Ollama : rien sur ta carte graphique"),
    };
    public static ModeleOllama Trouver(string tag) {
        foreach (ModeleOllama m in Locaux) if (m.Tag == tag) return m;
        foreach (ModeleOllama m in Cloud) if (m.Tag == tag) return m;
        return null;
    }
}

// Ollama : le logiciel gratuit qui fait tourner les modeles sur la carte graphique (API locale sur le port 11434).
public static class Ollama {
    public const string Base = "http://127.0.0.1:11434";
    static JavaScriptSerializer J = new JavaScriptSerializer();
    public static string Exe() {
        string[] c = { Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\Ollama\ollama.exe"),
                       Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Ollama\ollama.exe") };
        foreach (string p in c) if (File.Exists(p)) return p;
        foreach (string d in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';')) {
            try { string p = Path.Combine(d.Trim(), "ollama.exe"); if (d.Trim().Length > 0 && File.Exists(p)) return p; } catch { }
        }
        return null;
    }
    public static bool Installe() { return Exe() != null; }
    static HttpWebRequest Req(string chemin, string methode, int timeout) {
        HttpWebRequest r = (HttpWebRequest)WebRequest.Create(Base + chemin); r.Method = methode; r.Timeout = timeout; r.ReadWriteTimeout = timeout; r.Proxy = null; return r;
    }
    public static bool EnMarche() { try { using (WebResponse w = Req("/api/version", "GET", 1500).GetResponse()) return true; } catch { return false; } }
    public static bool Demarrer() {
        if (EnMarche()) return true;
        string exe = Exe(); if (exe == null) return false;
        try {
            string app = Path.Combine(Path.GetDirectoryName(exe), "ollama app.exe");
            ProcessStartInfo p = File.Exists(app) ? new ProcessStartInfo(app) : new ProcessStartInfo(exe, "serve");
            p.UseShellExecute = false; p.CreateNoWindow = true; p.WindowStyle = ProcessWindowStyle.Hidden; Process.Start(p);
        } catch { return false; }
        for (int i = 0; i < 50; i++) { Thread.Sleep(400); if (EnMarche()) return true; }
        return false;
    }
    // Modeles installes : nom -> taille sur le disque (octets).
    public static Dictionary<string, long> Modeles() {
        Dictionary<string, long> d = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);
        try {
            using (WebResponse w = Req("/api/tags", "GET", 4000).GetResponse())
            using (StreamReader sr = new StreamReader(w.GetResponseStream(), Encoding.UTF8)) {
                Dictionary<string, object> o = J.DeserializeObject(sr.ReadToEnd()) as Dictionary<string, object>;
                object[] ms = o != null && o.ContainsKey("models") ? o["models"] as object[] : null;
                if (ms != null) foreach (object x in ms) {
                    Dictionary<string, object> m = x as Dictionary<string, object>; if (m == null) continue;
                    string n = Convert.ToString(m.ContainsKey("name") ? m["name"] : m["model"]); long s = 0;
                    if (m.ContainsKey("size")) long.TryParse(Convert.ToString(m["size"], CultureInfo.InvariantCulture), out s);
                    d[n] = s;
                }
            }
        } catch { }
        return d;
    }
    public static bool Present(Dictionary<string, long> d, string tag) { return d.ContainsKey(tag) || (!tag.Contains(":") && d.ContainsKey(tag + ":latest")); }
    static void Corps(HttpWebRequest r, Dictionary<string, object> o) {
        r.ContentType = "application/json"; byte[] b = Encoding.UTF8.GetBytes(J.Serialize(o));
        using (Stream s = r.GetRequestStream()) s.Write(b, 0, b.Length);
    }
    // Telecharge un modele ; prog(statut, fait, total). Exception si erreur, OperationCanceledException si annule.
    public static void Telecharger(string tag, Action<string, long, long> prog, Func<bool> annule) {
        HttpWebRequest r = Req("/api/pull", "POST", 60000); r.ReadWriteTimeout = 15 * 60 * 1000;
        Dictionary<string, object> o0 = new Dictionary<string, object>(); o0["model"] = tag; o0["stream"] = true; Corps(r, o0);
        using (WebResponse w = r.GetResponse())
        using (StreamReader sr = new StreamReader(w.GetResponseStream(), Encoding.UTF8)) {
            string l;
            while ((l = sr.ReadLine()) != null) {
                if (annule != null && annule()) { r.Abort(); throw new OperationCanceledException(); }
                if (l.Trim().Length == 0) continue;
                Dictionary<string, object> o = J.DeserializeObject(l) as Dictionary<string, object>; if (o == null) continue;
                if (o.ContainsKey("error")) throw new Exception(Convert.ToString(o["error"]));
                string st = o.ContainsKey("status") ? Convert.ToString(o["status"]) : "";
                long fait = 0, tot = 0;
                if (o.ContainsKey("completed")) long.TryParse(Convert.ToString(o["completed"], CultureInfo.InvariantCulture), out fait);
                if (o.ContainsKey("total")) long.TryParse(Convert.ToString(o["total"], CultureInfo.InvariantCulture), out tot);
                prog(st, fait, tot);
                if (st == "success") return;
            }
        }
        throw new Exception("le téléchargement s'est arrêté avant la fin");
    }
    public static void Supprimer(string tag) {
        HttpWebRequest r = Req("/api/delete", "DELETE", 20000);
        Dictionary<string, object> o = new Dictionary<string, object>(); o["model"] = tag; Corps(r, o);
        using (WebResponse w = r.GetResponse()) { }
    }
    // Installe Ollama : winget si present, sinon l'installeur officiel (installation pour l'utilisateur, sans droits admin).
    public static bool InstallerOllama(Action<string> etat) {
        string winget = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\WindowsApps\winget.exe");
        if (File.Exists(winget)) {
            etat("Installation d'Ollama (winget)…");
            try {
                ProcessStartInfo p = new ProcessStartInfo(winget, "install --id Ollama.Ollama -e --silent --accept-package-agreements --accept-source-agreements");
                p.UseShellExecute = false; p.CreateNoWindow = true; Process.Start(p).WaitForExit(20 * 60 * 1000);
            } catch { }
            if (Installe()) return true;
        }
        try {
            etat("Téléchargement de l'installeur officiel d'Ollama…");
            string tmp = Path.Combine(Path.GetTempPath(), "OllamaSetup.exe");
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            using (WebClient wc = new WebClient()) wc.DownloadFile("https://ollama.com/download/OllamaSetup.exe", tmp);
            etat("Installation d'Ollama…");
            ProcessStartInfo p = new ProcessStartInfo(tmp, "/VERYSILENT /NORESTART /SUPPRESSMSGBOXES"); p.UseShellExecute = false;
            Process.Start(p).WaitForExit(20 * 60 * 1000);
        } catch (Exception ex) { etat("Échec : " + ex.Message); return false; }
        return Installe();
    }
    // Connexion au compte Ollama (modeles cloud) : « ollama signin » ouvre le navigateur.
    public static void ConnecterCompte() {
        string exe = Exe(); if (exe == null) return;
        ProcessStartInfo p = new ProcessStartInfo("cmd.exe", "/k \"title Compte Ollama & \"" + exe + "\" signin\""); p.UseShellExecute = true;
        Process.Start(p);
    }
}

public class FenetreConfirm : FenetreRonde {
    public bool Oui;
    public FenetreConfirm(Form parent, string titre, string texte, string bouton) {
        Size = new Size(500, 270);
        Location = new Point(parent.Left + (parent.Width - Width) / 2, parent.Top + Math.Max(20, (parent.Height - Height) / 2));
        Ui.Etiq(this, titre, 26, 22, Police.Gras(15), Ui.Texte);
        Label t = Ui.Paragraphe(this, texte, 28, 64, 444, Police.F(10.5f), Color.FromArgb(205, 203, 222));
        Pastille ok = new Pastille(); ok.Text = bouton; ok.Remplissage = Color.FromArgb(92, 72, 230); ok.Contour = Color.FromArgb(130, 108, 255); ok.Survol = Color.FromArgb(112, 92, 250);
        ok.Size = new Size(150, 38); ok.Cursor = Cursors.Hand; ok.Click += delegate { Oui = true; Close(); };
        Pastille non = new Pastille(); non.Text = "Annuler"; non.Size = new Size(110, 38); non.Cursor = Cursors.Hand; non.Click += delegate { Close(); };
        int y = t.Bottom + 26; Height = y + 62;
        ok.Location = new Point(Width - 26 - ok.Width, y); non.Location = new Point(ok.Left - 10 - non.Width, y);
        Controls.Add(ok); Controls.Add(non);
        KeyPreview = true;
        KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); else if (e.KeyCode == Keys.Return) { Oui = true; Close(); } };
    }
}

// Une ligne de la liste des modeles : nom, taille, verdict pour CE PC, bouton Telecharger / Utiliser / Supprimer.
public class LigneModele : PanneauRond {
    public ModeleOllama M; public Label Nom, Detail; public Pastille Badge, Bouton; public string TagModele;
    public LigneModele(ModeleOllama m, string tagSiInconnu, int largeur, string detail) {
        M = m; TagModele = m != null ? m.Tag : tagSiInconnu; Size = new Size(largeur, 64); Rayon = 14; Remplissage = Color.FromArgb(24, 23, 32);
        Nom = Ui.Etiq(this, m != null ? m.Nom : tagSiInconnu, 16, 11, Police.Demi(11.5f), Ui.Texte);
        Detail = Ui.Etiq(this, detail, 17, 37, Police.F(9), Ui.Gris);
        Bouton = new Pastille(); Bouton.Size = new Size(124, 32); Bouton.Location = new Point(largeur - 16 - 124, 16); Bouton.Cursor = Cursors.Hand; Controls.Add(Bouton);
        Badge = new Pastille(); Badge.Size = new Size(132, 24); Badge.Location = new Point(Bouton.Left - 12 - 132, 20); Badge.Font = Police.Demi(8.5f); Controls.Add(Badge);
        Detail.AutoSize = false; Detail.AutoEllipsis = true; Detail.Size = new Size(Badge.Left - 30, 18);
        Nom.AutoSize = false; Nom.AutoEllipsis = true; Nom.Size = new Size(Badge.Left - 24, 24);
    }
    public void Verdict(string texte, Color c) { Badge.Text = texte; Badge.ForeColor = c; Badge.Remplissage = Color.FromArgb(40, c); Badge.Contour = Color.FromArgb(110, c); Badge.Visible = texte.Length > 0; Badge.Invalidate(); }
    public void Etat(string texte, Color fond, Color bord, Color txt, bool actif) {
        Bouton.Text = texte; Bouton.Remplissage = fond; Bouton.Contour = bord; Bouton.ForeColor = txt; Bouton.Enabled = actif; Bouton.Cursor = actif ? Cursors.Hand : Cursors.Default; Bouton.Invalidate();
    }
}

public class FenetreReglages : FenetreRonde {
    ComboBox cbF, cbM; TextBox txtCle; Label etat, lblMachine, lblCloud; Panel pCle, pLocal, pCloud; Panel listeLocale, listeCloud;
    public bool Ok; string choixLocal, choixCloud; bool occupe, annuler;
    Dictionary<string, long> installes = new Dictionary<string, long>();
    List<LigneModele> lignes = new List<LigneModele>();
    static readonly string[] Choix = { "OpenRouter  ·  clé API (le plus simple)", "Anthropic  ·  clé API", "OpenAI  ·  clé API",
                                       "Modèle local  ·  100 % gratuit (hébergé automatiquement sur ta machine)", "Compte Ollama  ·  modèles cloud" };
    static readonly string[] Vendeurs = { "openrouter", "anthropic", "openai", "ollama", "ollama" };
    static readonly Color VioletFonce = Color.FromArgb(92, 72, 230), VioletBord = Color.FromArgb(130, 108, 255);

    public FenetreReglages(Form parent) {
        Size = new Size(680, 660);
        Location = Ui.SousOuCentre(this, parent);
        Ui.Etiq(this, "Réglages de SkyCraft", 26, 20, Police.Gras(16), Ui.Texte);
        BoutonFermer();
        string spec = Reglages.Spec();

        Ui.Etiq(this, "Avec quoi SkyCraft réfléchit-il ?", 28, 68, Police.Moyen(9.5f), Ui.Gris);
        cbF = new ComboBox(); cbF.DropDownStyle = ComboBoxStyle.DropDownList; cbF.FlatStyle = FlatStyle.Flat;
        cbF.BackColor = Ui.Champ; cbF.ForeColor = Ui.Texte; cbF.Font = Police.F(11); cbF.Location = new Point(28, 90); cbF.Width = 624;
        cbF.Items.AddRange(Choix); Controls.Add(cbF);

        // Cle API (OpenRouter, Anthropic, OpenAI)
        pCle = new Panel(); pCle.Location = new Point(0, 136); pCle.Size = new Size(Width, 400); pCle.BackColor = Color.Transparent; Controls.Add(pCle);
        Ui.Etiq(pCle, "Clé API (laisser vide pour garder l'actuelle)", 28, 6, Police.Moyen(9.5f), Ui.Gris);
        txtCle = new TextBox(); txtCle.UseSystemPasswordChar = true; txtCle.BorderStyle = BorderStyle.FixedSingle;
        txtCle.BackColor = Ui.Champ; txtCle.ForeColor = Ui.Texte; txtCle.Font = Police.F(11); txtCle.Location = new Point(28, 28); txtCle.Width = 624;
        pCle.Controls.Add(txtCle);
        etat = Ui.Etiq(pCle, "", 28, 60, Police.F(9), Ui.Vert);
        Ui.Etiq(pCle, "Modèle (liste ou nom exact)", 28, 90, Police.Moyen(9.5f), Ui.Gris);
        cbM = new ComboBox(); cbM.DropDownStyle = ComboBoxStyle.DropDown; cbM.FlatStyle = FlatStyle.Flat;
        cbM.BackColor = Ui.Champ; cbM.ForeColor = Ui.Texte; cbM.Font = Police.F(11); cbM.Location = new Point(28, 112); cbM.Width = 624;
        pCle.Controls.Add(cbM);
        Ui.Paragraphe(pCle, "Les modèles en ligne sont les plus précis. Tu paies à l'usage chez le fournisseur (souvent quelques centimes par tâche). Les captures de ton écran partent chez lui.",
            28, 156, 620, Police.F(9.5f), Ui.Gris);

        // Modele local (Ollama)
        pLocal = new Panel(); pLocal.Location = new Point(0, 136); pLocal.Size = new Size(Width, 450); pLocal.BackColor = Color.Transparent; Controls.Add(pLocal);
        lblMachine = Ui.Etiq(pLocal, "Analyse de ta machine…", 28, 4, Police.Demi(10), Color.FromArgb(190, 175, 255));
        Ui.Paragraphe(pLocal, "Gratuit, et ton écran ne quitte jamais ton PC. Plus lent et moins précis que les modèles en ligne. Seuls les modèles qui voient l'écran peuvent cliquer. DeepSeek n'existe qu'en cloud : choisis « Compte Ollama ».",
            28, 28, 620, Police.F(9), Ui.Gris);
        listeLocale = new Panel(); listeLocale.Location = new Point(24, 72); listeLocale.Size = new Size(636, 372); listeLocale.AutoScroll = true; listeLocale.BackColor = Ui.Fond; Ui.Sombre(listeLocale);
        pLocal.Controls.Add(listeLocale);

        // Compte Ollama (cloud)
        pCloud = new Panel(); pCloud.Location = new Point(0, 136); pCloud.Size = new Size(Width, 410); pCloud.BackColor = Color.Transparent; Controls.Add(pCloud);
        Ui.Paragraphe(pCloud, "Les modèles cloud d'Ollama tournent sur les serveurs d'Ollama avec ton compte (offre gratuite limitée, ou abonnement Ollama). Rien n'est installé sur ta carte graphique, mais les captures de ton écran partent chez Ollama.",
            28, 4, 620, Police.F(9.5f), Ui.Gris);
        Pastille connexion = new Pastille(); connexion.Text = "Se connecter à mon compte Ollama"; connexion.Size = new Size(290, 36); connexion.Location = new Point(28, 70);
        connexion.Remplissage = VioletFonce; connexion.Contour = VioletBord; connexion.Survol = Color.FromArgb(112, 92, 250); connexion.Cursor = Cursors.Hand;
        connexion.Click += delegate { Connexion(); }; pCloud.Controls.Add(connexion);
        lblCloud = Ui.Paragraphe(pCloud, "Une fenêtre s'ouvre : connecte-toi dans ton navigateur, puis reviens ici et ajoute un modèle.", 330, 72, 320, Police.F(9), Ui.Gris);
        listeCloud = new Panel(); listeCloud.Location = new Point(24, 124); listeCloud.Size = new Size(636, 300); listeCloud.AutoScroll = true; listeCloud.BackColor = Ui.Fond; Ui.Sombre(listeCloud);
        pCloud.Controls.Add(listeCloud);

        if (Reglages.Fournisseur(spec) == "ollama") { if (Reglages.EstCloudOllama(spec)) choixCloud = Reglages.Modele(spec); else choixLocal = Reglages.Modele(spec); }
        cbF.SelectedIndexChanged += delegate { Basculer(spec); };
        int i0 = Reglages.Fournisseur(spec) == "ollama" ? (Reglages.EstCloudOllama(spec) ? 4 : 3) : Math.Max(0, Array.IndexOf(Vendeurs, Reglages.Fournisseur(spec)));
        cbF.SelectedIndex = i0;

        Pastille ok = new Pastille(); ok.Text = "Enregistrer"; ok.Remplissage = VioletFonce; ok.Contour = VioletBord; ok.Survol = Color.FromArgb(112, 92, 250);
        ok.Size = new Size(140, 38); ok.Location = new Point(Width - 28 - 140, Height - 60); ok.Cursor = Cursors.Hand; ok.Click += delegate { Enregistrer(); };
        Pastille ann = new Pastille(); ann.Text = "Annuler"; ann.Size = new Size(110, 38); ann.Location = new Point(ok.Left - 10 - 110, Height - 60);
        ann.Cursor = Cursors.Hand; ann.Click += delegate { Close(); };
        Controls.Add(ok); Controls.Add(ann);
        KeyPreview = true;
        KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); else if (e.KeyCode == Keys.Return && !(ActiveControl is ComboBox)) { e.SuppressKeyPress = true; Enregistrer(); } };
        FormClosing += (s, e) => {
            if (!occupe) return;
            FenetreConfirm c = new FenetreConfirm(this, "Arrêter le téléchargement ?", "Un modèle est en train de se télécharger. Si tu fermes, le téléchargement s'arrête (tu pourras le reprendre plus tard).", "Arrêter");
            c.ShowDialog(this); if (c.Oui) annuler = true; else e.Cancel = true;
        };
        // Machine + modeles installes, sans bloquer la fenetre
        new Thread(() => {
            Machine.Analyser();
            if (Ollama.Installe()) { Ollama.Demarrer(); installes = Ollama.Modeles(); }
            try { BeginInvoke((Action)(() => { lblMachine.Text = "Ta machine :  " + Machine.Resume(); Remplir(); })); } catch { }
        }) { IsBackground = true }.Start();
        Remplir();
    }

    public void Onglet(int i) { if (i >= 0 && i < Choix.Length) cbF.SelectedIndex = i; }

    void Basculer(string spec) {
        int i = cbF.SelectedIndex;
        pCle.Visible = i <= 2; pLocal.Visible = i == 3; pCloud.Visible = i == 4;
        if (i <= 2) {
            string f = Vendeurs[i];
            cbM.Items.Clear(); cbM.Items.AddRange(Reglages.Modeles(f));
            cbM.Text = f == Reglages.Fournisseur(spec) ? Reglages.Modele(spec) : Reglages.Modeles(f)[0];
            etat.Text = Reglages.EtatCle(f); etat.ForeColor = etat.Text.StartsWith("Aucune") ? Ui.Orange : Ui.Vert;
        }
    }

    void Remplir() {
        listeLocale.Controls.Clear(); listeCloud.Controls.Clear(); lignes.Clear();
        int y = 0;
        foreach (ModeleOllama m in Catalogue.Locaux) {
            string d = Ui.Go(m.Go) + "  ·  " + m.Editeur + "  ·  " + m.Note;
            LigneModele l = new LigneModele(m, null, 610, d); l.Location = new Point(0, y); y += 72;
            LigneModele lc = l; l.Bouton.Click += delegate { Agir(lc); };
            listeLocale.Controls.Add(l); lignes.Add(l);
        }
        y = 0;
        foreach (ModeleOllama m in Catalogue.Cloud) {
            LigneModele l = new LigneModele(m, null, 610, m.Editeur + "  ·  " + m.Note); l.Location = new Point(0, y); y += 72;
            LigneModele lc = l; l.Bouton.Click += delegate { Agir(lc); };
            listeCloud.Controls.Add(l); lignes.Add(l);
        }
        Rafraichir();
    }

    void Rafraichir() {
        foreach (LigneModele l in lignes) {
            ModeleOllama m = l.M; bool pres = Ollama.Present(installes, m.Tag);
            bool choisi = m.Cloud ? m.Tag == choixCloud : m.Tag == choixLocal;
            if (!m.Vision) l.Verdict("Sans vision", Ui.Gris);
            else if (m.Cloud) l.Verdict("Cloud", Color.FromArgb(120, 200, 255));
            else { int v = Machine.Verdict(m.Go); l.Verdict(v == 0 ? "Recommandé" : v == 1 ? "Possible, lent" : "Trop lourd", v == 0 ? Ui.Vert : v == 1 ? Ui.Orange : Ui.Rouge); }
            if (choisi && pres) l.Etat("✓  Choisi", Color.FromArgb(22, 52, 36), Color.FromArgb(50, 120, 80), Ui.Vert, false);
            else if (pres) l.Etat("Utiliser", VioletFonce, VioletBord, Ui.Texte, true);
            else l.Etat(m.Cloud ? "Ajouter" : "Télécharger", Ui.Champ, Color.FromArgb(90, 86, 116), Ui.Texte, !occupe);
        }
    }

    static string Traduire(string st) {
        if (st.StartsWith("pulling manifest")) return "Préparation…";
        if (st.StartsWith("verifying")) return "Vérification…";
        if (st.StartsWith("writing")) return "Finalisation…";
        if (st == "success") return "Terminé";
        return "Téléchargement…";
    }

    void Agir(LigneModele l) {
        if (occupe) return;
        ModeleOllama m = l.M;
        if (Ollama.Present(installes, m.Tag)) { if (m.Cloud) choixCloud = m.Tag; else choixLocal = m.Tag; Rafraichir(); return; }
        string texte;
        if (m.Cloud) texte = "« " + m.Nom + " » tourne sur les serveurs d'Ollama avec ton compte : rien n'est installé sur ta carte graphique (quelques Ko seulement). Connecte-toi d'abord à ton compte Ollama si ce n'est pas fait.";
        else {
            int v = Machine.Verdict(m.Go);
            texte = "Cela va installer « " + m.Nom + " » (" + Ui.Go(m.Go) + ") sur ta carte graphique pour utiliser SkyCraft." +
                (Ollama.Installe() ? "" : " Le moteur qui fait tourner les modèles sur ta machine sera installé automatiquement juste avant.") +
                (v == 0 ? " Ta carte graphique le fait tourner sans souci." : v == 1 ? " Il dépasse la mémoire de ta carte graphique : il marchera, mais lentement." : " Il est trop lourd pour ce PC : il risque d'être très lent.") +
                (m.Vision ? "" : " Attention : il ne voit pas l'écran, SkyCraft ne pourra pas cliquer avec lui.") +
                " Le téléchargement prend quelques minutes.";
        }
        FenetreConfirm c = new FenetreConfirm(this, (m.Cloud ? "Ajouter " : "Installer ") + m.Nom + " ?", texte, m.Cloud ? "Ajouter" : "Installer");
        c.ShowDialog(this);
        if (!c.Oui) return;
        occupe = true; annuler = false; Rafraichir();
        l.Etat("Préparation…", Color.FromArgb(30, 34, 58), VioletBord, Ui.Texte, false);
        int dernier = -1;
        new Thread(() => {
            string erreur = null;
            try {
                if (!Ollama.Installe()) { Maj(l, "Moteur…"); if (!Ollama.InstallerOllama(s => Maj(l, "Moteur…"))) throw new Exception("le moteur des modèles locaux n'a pas pu s'installer"); }
                Maj(l, "Démarrage…");
                if (!Ollama.Demarrer()) throw new Exception("le moteur des modèles locaux ne démarre pas");
                Ollama.Telecharger(m.Tag, (st, fait, tot) => {
                    if (tot > 0 && st.StartsWith("pulling") && !st.StartsWith("pulling manifest")) {
                        int pc = (int)(fait * 100 / tot); if (pc == dernier) return; dernier = pc; Maj(l, pc + " %");
                    } else Maj(l, Traduire(st));
                }, () => annuler);
                installes = Ollama.Modeles();
            } catch (OperationCanceledException) { erreur = "annulé"; } catch (Exception ex) { erreur = ex.Message; }
            try {
                BeginInvoke((Action)(() => {
                    occupe = false;
                    if (erreur == null) { if (m.Cloud) choixCloud = m.Tag; else choixLocal = m.Tag; }
                    Rafraichir();
                    if (erreur != null && erreur != "annulé") new FenetreConfirm(this, "Ça n'a pas marché", "Le modèle n'a pas pu être installé : " + erreur + (m.Cloud ? " (es-tu connecté à ton compte Ollama ?)" : ""), "OK").ShowDialog(this);
                }));
            } catch { }
        }) { IsBackground = true }.Start();
    }
    void Maj(LigneModele l, string t) {
        try { BeginInvoke((Action)(() => l.Etat(t, Color.FromArgb(30, 34, 58), VioletBord, Ui.Texte, false))); } catch { }
    }

    void Connexion() {
        if (Ollama.Installe()) { Ollama.Demarrer(); Ollama.ConnecterCompte(); return; }
        FenetreConfirm c = new FenetreConfirm(this, "Installer Ollama ?", "Pour utiliser ton compte Ollama, il faut d'abord installer Ollama (gratuit, environ 1 Go). On l'installe maintenant ?", "Installer");
        c.ShowDialog(this); if (!c.Oui) return;
        lblCloud.Text = "Installation d'Ollama…"; occupe = true;
        new Thread(() => {
            bool okI = Ollama.InstallerOllama(s => { try { BeginInvoke((Action)(() => lblCloud.Text = s)); } catch { } });
            if (okI) Ollama.Demarrer();
            try { BeginInvoke((Action)(() => { occupe = false; lblCloud.Text = okI ? "Ollama est installé. Connecte-toi dans la fenêtre qui s'ouvre, puis ajoute un modèle." : "Ollama n'a pas pu s'installer : télécharge-le sur ollama.com."; if (okI) Ollama.ConnecterCompte(); Rafraichir(); })); } catch { }
        }) { IsBackground = true }.Start();
    }

    void Enregistrer() {
        int i = cbF.SelectedIndex;
        if (i == 3 || i == 4) {
            string tag = i == 3 ? choixLocal : choixCloud;
            if (tag == null || !Ollama.Present(installes, tag)) {
                new FenetreConfirm(this, "Choisis un modèle", i == 3 ? "Télécharge un modèle (bouton « Télécharger »), puis clique sur « Utiliser »." : "Connecte-toi à ton compte Ollama, ajoute un modèle, puis clique sur « Utiliser ».", "OK").ShowDialog(this);
                return;
            }
            Reglages.EcrireSpec("ollama:" + tag); Ok = true; Close(); return;
        }
        string f = Vendeurs[i];
        string mo = cbM.Text.Trim();
        if (mo.Length == 0) { etat.Text = "Choisis un modèle"; etat.ForeColor = Ui.Orange; return; }
        if (txtCle.Text.Trim().Length > 0) Reglages.SauverCle(f, txtCle.Text.Trim());
        Reglages.EcrireSpec(f + ":" + mo);
        Ok = true; Close();
    }
}

// Le « ? » : a quoi sert SkyCraft, comment l'utiliser, et les modeles installes (avec Supprimer).
public class FenetreAide : FenetreRonde {
    Panel contenu, listeModeles; int yListe;
    public FenetreAide(Form parent) {
        Size = new Size(700, 700);
        Location = Ui.SousOuCentre(this, parent);
        Ui.Etiq(this, "SkyCraft, mode d'emploi", 26, 20, Police.Gras(16), Ui.Texte);
        BoutonFermer();
        contenu = new Panel(); contenu.Location = new Point(10, 64); contenu.Size = new Size(Width - 20, Height - 80); contenu.AutoScroll = true; contenu.BackColor = Ui.Fond; Ui.Sombre(contenu);
        Controls.Add(contenu);
        int y = 4; int L = 620;
        y = Section("C'est quoi ?", "Une IA qui utilise ton ordinateur à ta place. Tu écris (ou dictes) une tâche, elle regarde ton écran, clique et tape jusqu'à ce que ce soit fait. C'est l'alternative gratuite et open source à OpenAI Skydive, pour Windows.", y, L);
        y = Section("Comment l'utiliser",
            "•  Ctrl+Espace : ouvrir la barre, n'importe où\n" +
            "•  Entrée : lancer la tâche   ·   Tab : mode AUTO (il agit seul) ou MANUEL (il te demande avant chaque action)\n" +
            "•  Ctrl+Espace pendant une tâche : tout arrêter (Échap deux fois marche aussi)\n" +
            "•  Mémoire : la tâche suivante reprend la conversation ; « + Nouvelle » repart de zéro, « Historique » rouvre une ancienne conversation\n" +
            "•  La poignée en bas au centre déplace la barre", y, L);
        y = Section("Quel modèle choisir ? (le rouage ⚙)",
            "•  Clé API (OpenRouter, Anthropic, OpenAI) : les plus précis ; tu paies à l'usage, souvent quelques centimes par tâche.\n" +
            "•  Modèle local : 100 % gratuit, hébergé automatiquement sur ta machine, et ton écran ne quitte jamais ton PC. SkyCraft analyse ta carte graphique et te dit quels modèles elle fait tourner. Plus lent et moins précis que les modèles en ligne.\n" +
            "•  Compte Ollama : des modèles cloud (dont DeepSeek V4.1 Flash) avec ton compte Ollama, sans rien installer sur ta carte.", y, L);
        y = Section("Et mon abonnement ChatGPT ou Claude ?",
            "Pas pour l'instant. Claude : Anthropic interdit aux applications tierces d'utiliser un abonnement Claude.ai, il faut une clé API Anthropic. ChatGPT : le moteur Freefall sait utiliser l'abonnement via le Codex CLI d'OpenAI, mais pas encore sur Windows.", y, L);
        y = Section("Supprimer un modèle local",
            "Clique sur « Supprimer » à côté du modèle ci-dessous : il est effacé de ton disque et la place est libérée. Tu peux le retélécharger quand tu veux depuis le rouage.", y, L);
        listeModeles = new Panel(); listeModeles.Location = new Point(14, y); listeModeles.Size = new Size(640, 80); listeModeles.BackColor = Color.Transparent; contenu.Controls.Add(listeModeles);
        yListe = y;
        Ui.Paragraphe(listeModeles, "Recherche des modèles installés…", 4, 6, 600, Police.F(9.5f), Ui.Gris);
        KeyPreview = true;
        KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); };
        Charger();
    }
    int Section(string titre, string texte, int y, int L) {
        Ui.Etiq(contenu, titre, 16, y, Police.Demi(12.5f), Color.FromArgb(200, 186, 255));
        Label t = Ui.Paragraphe(contenu, texte, 17, y + 28, L, Police.F(10), Color.FromArgb(214, 212, 230));
        return t.Bottom + 22;
    }
    void Charger() {
        new Thread(() => {
            bool inst = Ollama.Installe(); Dictionary<string, long> d = new Dictionary<string, long>();
            if (inst) { Ollama.Demarrer(); d = Ollama.Modeles(); }
            try { BeginInvoke((Action)(() => Afficher(inst, d))); } catch { }
        }) { IsBackground = true }.Start();
    }
    void Afficher(bool inst, Dictionary<string, long> d) {
        listeModeles.Controls.Clear();
        string spec = Reglages.Spec();
        if (!inst || d.Count == 0) {
            Ui.Paragraphe(listeModeles, inst ? "Aucun modèle installé sur ce PC." : "Aucun modèle local sur ce PC pour l'instant.", 4, 6, 600, Police.F(10), Ui.Gris);
            listeModeles.Height = 40; return;
        }
        int y = 0; long total = 0;
        foreach (KeyValuePair<string, long> kv in d) {
            ModeleOllama m = Catalogue.Trouver(kv.Key); total += kv.Value;
            bool utilise = Reglages.Fournisseur(spec) == "ollama" && Reglages.Modele(spec) == kv.Key;
            string det = (kv.Value > 0 ? Ui.Go(kv.Value / 1073741824.0) + " sur le disque" : "cloud (rien sur le disque)") + (utilise ? "  ·  utilisé par SkyCraft" : "");
            LigneModele l = new LigneModele(m, kv.Key, 610, det); l.Location = new Point(0, y); y += 72;
            l.Verdict(utilise ? "En service" : "", Ui.Vert);
            l.Etat("Supprimer", Color.FromArgb(46, 24, 30), Color.FromArgb(110, 50, 62), Ui.Rouge, true);
            string tag = kv.Key; LigneModele lc = l;
            l.Bouton.Click += delegate {
                FenetreConfirm c = new FenetreConfirm(this, "Supprimer " + (m != null ? m.Nom : tag) + " ?", "Le modèle est effacé de ton disque" + (kv.Value > 0 ? " (" + Ui.Go(kv.Value / 1073741824.0) + " libérés)" : "") + ". Tu pourras le retélécharger depuis le rouage." + (utilise ? " SkyCraft l'utilise en ce moment : choisis-en un autre dans le rouage." : ""), "Supprimer");
                c.ShowDialog(this); if (!c.Oui) return;
                lc.Etat("Suppression…", Color.FromArgb(46, 24, 30), Color.FromArgb(110, 50, 62), Ui.Rouge, false);
                new Thread(() => {
                    string err = null; try { Ollama.Supprimer(tag); } catch (Exception ex) { err = ex.Message; }
                    try { BeginInvoke((Action)(() => { if (err != null) new FenetreConfirm(this, "Ça n'a pas marché", err, "OK").ShowDialog(this); Charger(); })); } catch { }
                }) { IsBackground = true }.Start();
            };
            listeModeles.Controls.Add(l);
        }
        Label tot = Ui.Etiq(listeModeles, "Total sur le disque : " + Ui.Go(total / 1073741824.0), 4, y + 4, Police.Demi(9.5f), Ui.Gris);
        listeModeles.Height = y + 40;
    }
}

public class Echange {
    public string Tache { get; set; }
    public string Resultat { get; set; }
    public List<string> Actions { get; set; }
    public string Date { get; set; }
}
public class Conversation {
    public string Id { get; set; }
    public string Debut { get; set; }
    public List<Echange> Echanges { get; set; }
    public string Titre() { return Echanges != null && Echanges.Count > 0 ? Echanges[0].Tache : "(vide)"; }
}

// Memoire : une conversation = la suite des taches deja faites ; elle est rappelee a l'agent a chaque nouvelle tache.
public static class Memoire {
    static string D { get { return Path.Combine(Reglages.Dir, "conversations"); } }
    static string FichierCourant { get { return Path.Combine(Reglages.Dir, "conversation-courante.txt"); } }
    static JavaScriptSerializer J = new JavaScriptSerializer();
    public static Conversation Courante;
    public static void Charger() {
        string id = null;
        try { if (File.Exists(FichierCourant)) id = File.ReadAllText(FichierCourant).Trim(); } catch { }
        Courante = string.IsNullOrEmpty(id) ? null : Lire(id);
        if (Courante == null) Nouvelle();
    }
    public static Conversation Lire(string id) {
        try {
            string p = Path.Combine(D, id + ".json");
            if (!File.Exists(p)) return null;
            Conversation c = J.Deserialize<Conversation>(File.ReadAllText(p, Encoding.UTF8));
            if (c.Echanges == null) c.Echanges = new List<Echange>();
            return c;
        } catch { return null; }
    }
    public static void Nouvelle() {
        Courante = new Conversation { Id = DateTime.Now.ToString("yyyyMMdd-HHmmss"), Debut = DateTime.Now.ToString("dd/MM HH:mm"), Echanges = new List<Echange>() };
        Marquer();
    }
    public static void Ouvrir(Conversation c) { Courante = c; Marquer(); }
    static void Marquer() { try { Directory.CreateDirectory(Reglages.Dir); File.WriteAllText(FichierCourant, Courante.Id); } catch { } }
    public static void Ajouter(Echange e) {
        Courante.Echanges.Add(e);
        try { Directory.CreateDirectory(D); File.WriteAllText(Path.Combine(D, Courante.Id + ".json"), J.Serialize(Courante), new UTF8Encoding(false)); } catch { }
        Marquer();
    }
    public static List<Conversation> Liste(int n) {
        List<Conversation> L = new List<Conversation>();
        if (!Directory.Exists(D)) return L;
        FileInfo[] fs = new DirectoryInfo(D).GetFiles("*.json");
        Array.Sort(fs, (a, b) => b.LastWriteTime.CompareTo(a.LastWriteTime));
        foreach (FileInfo f in fs) {
            Conversation c = Lire(Path.GetFileNameWithoutExtension(f.Name));
            if (c != null && c.Echanges.Count > 0) L.Add(c);
            if (L.Count >= n) break;
        }
        return L;
    }
    public static string Court(string s, int n) { s = (s ?? "").Replace("\r", " ").Replace("\n", " ").Trim(); return s.Length > n ? s.Substring(0, n) + "…" : s; }
    // Ce que l'agent doit savoir de la conversation (les 6 derniers echanges, 3 800 caracteres au plus).
    public static string Contexte() {
        if (Courante == null || Courante.Echanges.Count == 0) return "";
        StringBuilder sb = new StringBuilder(" -- Earlier in this same conversation (already done; the screen now shows the result: continue from there and do not redo it unless the user asks): ");
        int k = 1;
        for (int i = Math.Max(0, Courante.Echanges.Count - 6); i < Courante.Echanges.Count; i++) {
            Echange e = Courante.Echanges[i];
            sb.Append("(" + (k++) + ") User asked: " + Court(e.Tache, 300) + " => Result: " + Court(e.Resultat, 300));
            if (e.Actions != null && e.Actions.Count > 0) sb.Append(" ; actions: " + Court(string.Join(" ; ", e.Actions.ToArray()), 400));
            sb.Append(". ");
        }
        string r = sb.ToString();
        return r.Length > 3800 ? " -- " + r.Substring(r.Length - 3790) : r;
    }
}

public class FenetreHistorique : FenetreRonde {
    public Conversation Choix;
    public FenetreHistorique(Form parent) {
        List<Conversation> L = Memoire.Liste(10);
        Size = new Size(parent.Width, 70 + Math.Max(1, L.Count) * 46 + 16);
        Location = new Point(parent.Left, parent.Bottom + 10);
        Ui.Etiq(this, "Historique des conversations", 22, 18, Police.Gras(13.5f), Ui.Texte);
        BoutonFermer();
        if (L.Count == 0) Ui.Etiq(this, "Aucune conversation enregistrée pour l'instant.", 22, 68, Police.F(10), Ui.Gris);
        for (int i = 0; i < L.Count; i++) {
            Conversation c = L[i];
            Pastille p = new Pastille(); p.Size = new Size(Width - 44, 38); p.Location = new Point(22, 64 + i * 46); p.Cursor = Cursors.Hand; p.Font = Police.Moyen(9.5f);
            p.Text = c.Debut + "   ·   " + Memoire.Court(c.Titre(), 70) + "   ·   " + c.Echanges.Count + (c.Echanges.Count > 1 ? " échanges" : " échange");
            if (Memoire.Courante != null && c.Id == Memoire.Courante.Id) { p.Contour = Ui.Violet; p.ForeColor = Ui.Violet; }
            p.Click += delegate { Choix = c; Close(); };
            Controls.Add(p);
        }
        KeyPreview = true;
        KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); };
    }
}

public class SkyCraftBarre {
    // Le cerveau Python installe par le MSI officiel de Freefall.
    static string TrouverPython() {
        string env = Environment.GetEnvironmentVariable("FREEFALL_PYTHON");
        if (!string.IsNullOrEmpty(env) && File.Exists(env)) return env;
        string[] bases = { Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                           Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
                           Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs") };
        foreach (string b in bases) {
            if (string.IsNullOrEmpty(b)) continue;
            string p = Path.Combine(b, @"Freefall\brain\python\python.exe");
            if (File.Exists(p)) return p;
        }
        return null;
    }
    static string Dir = Reglages.Dir;
    const int HK_BARRE = 1, HK_OUI = 2, HK_NON = 3;

    HotkeyWin hk; FenetreRonde saisie; TextBox box; Pastille pMode, pModele, pRouage, pAide, pNouvelle, pHisto; Label lblTokens, lblConv; Bandeau band; PanneauRond champ;
    string tacheCourante, resultatRun; List<string> actionsRun = new List<string>(); bool arretUser; string specRun;
    Process proc; bool manuel; bool enQuestion; StreamWriter log;
    System.Windows.Forms.Timer cacheTimer, tokTimer;
    string jsonl; long jsonlPos; string reste = ""; long tokIn, tokOut; double[] prix; bool bandFerme;

    public static void Run(bool montrer, string dossierScript) {
        Police.Charger(Path.Combine(Reglages.Dir, "fonts"), dossierScript == null ? null : Path.Combine(dossierScript, "assets", "fonts"), dossierScript == null ? null : Path.Combine(dossierScript, "fonts"));
        new SkyCraftBarre().Start(montrer);
    }

    void LireMode() { string f = Path.Combine(Dir, "mode.txt"); manuel = File.Exists(f) && File.ReadAllText(f).Trim().ToLower() == "manuel"; }
    void EcrireMode() { File.WriteAllText(Path.Combine(Dir, "mode.txt"), manuel ? "manuel" : "auto"); }
    void MajMode() {
        pMode.Text = manuel ? "●  MANUEL  ·  il te demande" : "●  AUTO  ·  il agit seul";
        pMode.ForeColor = manuel ? Ui.Orange : Ui.Vert;
        pMode.Remplissage = manuel ? Color.FromArgb(54, 42, 18) : Color.FromArgb(20, 50, 34);
        pMode.Contour = manuel ? Color.FromArgb(112, 86, 32) : Color.FromArgb(42, 104, 66);
        pMode.Invalidate();
    }
    void MajModele() { pModele.Text = Reglages.NomLisible(Reglages.Spec()); }
    void MajTokens() { long[] t = Reglages.LireTokens(); double[] d = Reglages.LirePrix();
        lblTokens.Text = "Dernière " + Ui.Court(t[0]) + " tk " + Prix.Texte(d[0]) + "  ·  Total " + Ui.Court(t[1]) + " tk " + Prix.Texte(d[1]); }

    void Start(bool montrer) {
        Reglages.Migrer();
        Memoire.Charger();
        LireMode();
        hk = new HotkeyWin();
        if (!hk.Register(HK_BARRE, 0x2, 0x20)) { MessageBox.Show("Ctrl+Espace est déjà pris par un autre logiciel (ou SkyCraft, ou l'ancienne barre Freefall, tourne déjà).", "SkyCraft"); return; }
        hk.Pressed += OnHotkey;

        saisie = new FenetreRonde(); saisie.Text = "SkyCraft"; saisie.Size = new Size(820, 230); saisie.RayonFenetre = 22;
        Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Point? pb = Reglages.LirePos("barre");
        saisie.Location = pb.HasValue ? pb.Value : new Point(wa.X + (wa.Width - saisie.Width) / 2, wa.Y + 60);
        saisie.Deplace += delegate { Reglages.SauverPos("barre", saisie.Location); };

        PictureBox logo = new PictureBox(); logo.Size = new Size(30, 30); logo.Location = new Point(22, 16); logo.SizeMode = PictureBoxSizeMode.Zoom; logo.BackColor = Color.Transparent;
        try { string lp = Path.Combine(Dir, "skycraft-64.png"); if (File.Exists(lp)) logo.Image = Image.FromFile(lp); } catch { }
        Label titre = Ui.Etiq(saisie, "SkyCraft", 58, 17, Police.Gras(14.5f), Ui.Texte);
        Pastille raccourci = new Pastille(); raccourci.Text = "Ctrl + Espace"; raccourci.Font = Police.Demi(8.5f); raccourci.Size = new Size(98, 22);
        raccourci.Location = new Point(158, 22); raccourci.Remplissage = Color.FromArgb(38, 34, 60); raccourci.Contour = Color.FromArgb(76, 68, 120); raccourci.ForeColor = Color.FromArgb(190, 176, 255);

        Pastille pFermer = new Pastille(); pFermer.Text = "✕"; pFermer.Font = new Font("Segoe UI Symbol", 11); pFermer.Size = new Size(36, 32);
        pFermer.Location = new Point(saisie.Width - 22 - 36, 15); pFermer.Cursor = Cursors.Hand; pFermer.Click += delegate { saisie.Hide(); };
        pFermer.Remplissage = Color.FromArgb(44, 26, 32); pFermer.Contour = Color.FromArgb(92, 46, 56); pFermer.ForeColor = Ui.Rouge;
        pRouage = new Pastille(); pRouage.Text = "⚙"; pRouage.Font = new Font("Segoe UI Symbol", 13); pRouage.Size = new Size(36, 32);
        pRouage.Location = new Point(pFermer.Left - 8 - 36, 15); pRouage.Cursor = Cursors.Hand; pRouage.Click += delegate { OuvrirReglages(); };
        pAide = new Pastille(); pAide.Text = "?"; pAide.Font = Police.Gras(12); pAide.Size = new Size(36, 32);
        pAide.Location = new Point(pRouage.Left - 8 - 36, 15); pAide.Cursor = Cursors.Hand; pAide.Click += delegate { OuvrirAide(); };
        pAide.ForeColor = Color.FromArgb(190, 176, 255);
        pModele = new Pastille(); pModele.ForeColor = Color.FromArgb(206, 204, 222); pModele.Size = new Size(300, 32); pModele.Font = Police.Moyen(9.5f);
        pModele.Location = new Point(pAide.Left - 8 - 300, 15); pModele.Cursor = Cursors.Hand; pModele.Click += delegate { OuvrirReglages(); };

        champ = new PanneauRond(); champ.Location = new Point(22, 62); champ.Size = new Size(776, 54); champ.Rayon = 18;
        box = new TextBox(); box.Font = Police.F(14.5f); box.BackColor = Ui.Champ; box.ForeColor = Ui.Texte;
        box.BorderStyle = BorderStyle.None; box.Location = new Point(18, 14); box.Width = 740; box.AcceptsTab = true;
        box.GotFocus += delegate { champ.Contour = Color.FromArgb(150, 130, 255); champ.Epaisseur = 1.6f; champ.Invalidate(); };
        box.LostFocus += delegate { champ.Contour = Ui.Bord; champ.Epaisseur = 1f; champ.Invalidate(); };
        champ.Controls.Add(box);

        pMode = new Pastille(); pMode.Size = new Size(214, 30); pMode.Location = new Point(22, 130); pMode.Cursor = Cursors.Hand;
        pMode.Click += delegate { manuel = !manuel; EcrireMode(); MajMode(); box.Focus(); };
        Label aide = Ui.Etiq(saisie, "Tab mode  ·  Entrée lancer  ·  Échap fermer", 248, 137, Police.F(9), Ui.Gris);
        lblTokens = Ui.Etiq(saisie, "", saisie.Width - 22 - 320, 136, Police.Demi(9.5f), Ui.Violet); lblTokens.AutoSize = false;
        lblTokens.Size = new Size(320, 20); lblTokens.TextAlign = ContentAlignment.TopRight;

        // Memoire : la conversation en cours, « + Nouvelle » et « Historique ».
        lblConv = Ui.Etiq(saisie, "", 22, 174, Police.F(9.5f), Ui.Gris); lblConv.AutoSize = false; lblConv.AutoEllipsis = true; lblConv.Size = new Size(520, 20);
        pHisto = new Pastille(); pHisto.Text = "Historique"; pHisto.Size = new Size(112, 28); pHisto.Location = new Point(saisie.Width - 22 - 112, 169); pHisto.Cursor = Cursors.Hand;
        pHisto.Click += delegate { OuvrirHistorique(); };
        pNouvelle = new Pastille(); pNouvelle.Text = "+ Nouvelle"; pNouvelle.Size = new Size(112, 28); pNouvelle.Location = new Point(pHisto.Left - 8 - 112, 169); pNouvelle.Cursor = Cursors.Hand;
        pNouvelle.ForeColor = Color.FromArgb(190, 176, 255); pNouvelle.Click += delegate { Memoire.Nouvelle(); MajConv(); box.Focus(); };
        Poignee grip = new Poignee(); grip.Location = new Point((saisie.Width - grip.Width) / 2, 210);

        saisie.Controls.AddRange(new Control[] { logo, raccourci, pFermer, pRouage, pAide, pModele, champ, pMode, pNouvelle, pHisto, grip });
        box.KeyDown += OnBoxKey;
        MajMode(); MajModele(); MajTokens(); MajConv();

        band = new Bandeau();
        Point? pd = Reglages.LirePos("bandeau"); if (pd.HasValue) band.Location = pd.Value;
        band.Deplace += delegate { Reglages.SauverPos("bandeau", band.Location); };
        band.Croix.Click += delegate { bandFerme = true; band.Hide(); };
        cacheTimer = new System.Windows.Forms.Timer(); cacheTimer.Interval = 7000;
        cacheTimer.Tick += delegate { cacheTimer.Stop(); if (proc == null) band.Hide(); };
        tokTimer = new System.Windows.Forms.Timer(); tokTimer.Interval = 700; tokTimer.Tick += delegate { LireTokensRun(); };
        string ouvrir = (Environment.GetEnvironmentVariable("SKYCRAFT_OUVRIR") ?? "").ToLower();
        if (montrer || ouvrir.Length > 0) {
            System.Windows.Forms.Timer t0 = new System.Windows.Forms.Timer(); t0.Interval = 300;
            t0.Tick += delegate { t0.Stop(); MontrerBarre(); if (ouvrir == "reglages") OuvrirReglages(); else if (ouvrir == "reglages-local") OuvrirReglages(3); else if (ouvrir == "reglages-cloud") OuvrirReglages(4); else if (ouvrir == "aide") OuvrirAide(); };
            t0.Start();
        }
        Application.Run();
    }

    public void MontrerBarre() {
        box.Text = ""; LireMode(); MajMode(); MajModele(); MajTokens(); MajConv();
        saisie.Show(); saisie.Activate(); box.Focus();
    }

    void MajConv() {
        Conversation c = Memoire.Courante;
        if (c == null || c.Echanges.Count == 0) { lblConv.Text = "Nouvelle conversation  ·  la tâche suivante reprendra là où il s'est arrêté"; lblConv.ForeColor = Ui.Gris; return; }
        Echange d = c.Echanges[c.Echanges.Count - 1];
        lblConv.Text = "Conversation  ·  " + c.Echanges.Count + (c.Echanges.Count > 1 ? " échanges" : " échange") + "  ·  dernier : " + Memoire.Court(string.IsNullOrEmpty(d.Resultat) ? d.Tache : d.Resultat, 80);
        lblConv.ForeColor = Color.FromArgb(190, 176, 255);
    }

    void OuvrirHistorique() {
        FenetreHistorique h = new FenetreHistorique(saisie);
        h.ShowDialog(saisie);
        if (h.Choix != null) Memoire.Ouvrir(h.Choix);
        MajConv(); saisie.Activate(); box.Focus();
    }

    void OuvrirReglages() { OuvrirReglages(-1); }
    void OuvrirReglages(int onglet) {
        FenetreReglages r = new FenetreReglages(saisie); r.Onglet(onglet);
        r.ShowDialog(saisie);
        if (r.Ok) MajModele();
        saisie.Activate(); box.Focus();
    }

    void OuvrirAide() {
        FenetreAide a = new FenetreAide(saisie);
        a.ShowDialog(saisie);
        MajModele(); saisie.Activate(); box.Focus();
    }

    void OnBoxKey(object s, KeyEventArgs e) {
        if (e.KeyCode == Keys.Escape) { e.SuppressKeyPress = true; saisie.Hide(); }
        else if (e.KeyCode == Keys.N && e.Control) { e.SuppressKeyPress = true; Memoire.Nouvelle(); MajConv(); }
        else if (e.KeyCode == Keys.Tab) { e.SuppressKeyPress = true; manuel = !manuel; EcrireMode(); MajMode(); }
        else if (e.KeyCode == Keys.Return) {
            e.SuppressKeyPress = true;
            string tache = box.Text.Trim();
            saisie.Hide();
            if (tache.Length > 0) Lancer(tache);
        }
    }

    void OnHotkey(int id) {
        if (id == HK_BARRE) {
            if (proc != null) { Arreter(); return; }
            if (saisie.Visible) { saisie.Hide(); return; }
            MontrerBarre();
        } else if (id == HK_OUI) Repondre(true);
        else if (id == HK_NON) Repondre(false);
    }

    void Afficher(string l1, string l2, Color c) {
        if (l1 != null) band.L1.Text = l1;
        band.L2.Text = l2; band.L2.ForeColor = c;
        if (!band.Visible && !bandFerme) band.Show();
    }
    double Cout() { return prix == null ? -1 : tokIn * prix[0] + tokOut * prix[1]; }
    void MajBandeauTokens() { band.L3.Text = Ui.Court(tokIn + tokOut) + " tokens  ·  " + Prix.TexteRun(specRun ?? Reglages.Spec(), Cout()); }

    void Lancer(string tache) {
        string spec = Reglages.Spec();
        string f = Reglages.Fournisseur(spec);
        string PY = TrouverPython();
        bandFerme = false;
        if (PY == null) {
            Afficher("SkyCraft  ·  moteur introuvable", "Le moteur Freefall n'est pas installé : relance l'installation de SkyCraft (voir le README).", Color.FromArgb(255, 120, 120));
            cacheTimer.Stop(); cacheTimer.Start(); return;
        }
        if (f == "ollama") {
            if (!Ollama.Installe()) {
                Afficher("SkyCraft  ·  modèle local pas installé", "Aucun modèle local sur ce PC : rouage ⚙ → Modèle local → Télécharger.", Ui.Orange);
                cacheTimer.Stop(); cacheTimer.Start(); MontrerBarre(); box.Text = tache; OuvrirReglages(); return;
            }
            if (!Ollama.EnMarche()) {
                Afficher("SkyCraft  ·  " + Reglages.NomLisible(spec), "Je réveille le modèle local…", Ui.Texte); Application.DoEvents();
                if (!Ollama.Demarrer()) { Afficher(null, "Le modèle local ne démarre pas : redémarre le PC ou réinstalle le modèle depuis le rouage ⚙.", Ui.Orange); cacheTimer.Stop(); cacheTimer.Start(); return; }
            }
            if (!Ollama.Present(Ollama.Modeles(), Reglages.Modele(spec))) {
                Afficher("SkyCraft  ·  modèle absent", "Ce modèle n'est plus sur ton PC : rouage ⚙ → télécharge-le ou choisis-en un autre.", Ui.Orange);
                cacheTimer.Stop(); cacheTimer.Start(); MontrerBarre(); box.Text = tache; OuvrirReglages(); return;
            }
        } else if (!Reglages.ACle(f)) {
            Afficher("SkyCraft  ·  clé API manquante", "Aucune clé pour " + Reglages.NomLisible(spec) + " : clique sur le rouage et colle ta clé.", Ui.Orange);
            cacheTimer.Stop(); cacheTimer.Start();
            MontrerBarre(); box.Text = tache; OuvrirReglages(); return;
        }
        Directory.CreateDirectory(Path.Combine(Dir, "runs"));
        log = new StreamWriter(Path.Combine(Dir, "runs", "barre-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".log"), false, new UTF8Encoding(false));
        log.AutoFlush = true;
        string cons = "";
        try { string cf = Path.Combine(Dir, "consignes.txt"); if (File.Exists(cf)) cons = File.ReadAllText(cf).Trim(); } catch { }
        string t = ("Task: " + tache + Memoire.Contexte() + (cons.Length > 0 ? " -- Standing instructions: " + cons : "")).Replace("\"", "'");
        tacheCourante = tache; resultatRun = null; actionsRun = new List<string>(); arretUser = false; specRun = spec;
        string args = "-I -B -u -X utf8 -m freefall.cli run --live --yes-live --display 1 --decider local --max-turns 40"
            + " --provider \"" + spec + "\" --runs-dir \"" + Path.Combine(Dir, "runs") + "\""
            + (manuel ? "" : " --no-confirm") + " --text \"" + t + "\"";
        ProcessStartInfo psi = new ProcessStartInfo(PY, args);
        psi.UseShellExecute = false; psi.CreateNoWindow = true;
        psi.RedirectStandardInput = true; psi.RedirectStandardOutput = true; psi.RedirectStandardError = true;
        psi.StandardOutputEncoding = Encoding.UTF8; psi.StandardErrorEncoding = Encoding.UTF8;
        int i = Array.IndexOf(Reglages.Fournisseurs, f);
        string cle = Reglages.LireCle(f);
        if (i >= 0 && cle != null) psi.EnvironmentVariables[Reglages.EnvCle[i]] = cle;
        log.WriteLine("tache: " + tache); log.WriteLine("conversation: " + Memoire.Courante.Id + " (" + Memoire.Courante.Echanges.Count + " echanges avant)"); log.WriteLine("args: " + args);
        jsonl = null; jsonlPos = 0; reste = ""; tokIn = 0; tokOut = 0; prix = null; bandFerme = false;
        new Thread(() => { double[] p = Prix.Pour(spec); band.BeginInvoke((Action)(() => { prix = p; MajBandeauTokens(); })); }) { IsBackground = true }.Start();
        proc = new Process(); proc.StartInfo = psi; proc.EnableRaisingEvents = true;
        proc.Exited += delegate { band.BeginInvoke((Action)Fini); };
        proc.Start();
        Afficher("SkyCraft  ·  " + (manuel ? "MANUEL" : "AUTO") + "  ·  " + Reglages.NomLisible(spec) + (Memoire.Courante.Echanges.Count > 0 ? "  ·  suite (" + Memoire.Courante.Echanges.Count + ")" : "") + "  ·  Ctrl+Espace = stop",
                 "Je regarde l'écran...  (lâche la souris)", Ui.Texte);
        MajBandeauTokens();
        tokTimer.Start();
        new Thread(() => Lire(proc.StandardOutput)) { IsBackground = true }.Start();
        new Thread(() => Lire(proc.StandardError)) { IsBackground = true }.Start();
    }

    void Lire(StreamReader r) {
        StringBuilder sb = new StringBuilder();
        int c;
        while ((c = r.Read()) != -1) {
            if (c == '\n') { string ligne = sb.ToString().TrimEnd('\r'); sb.Length = 0; band.BeginInvoke((Action)(() => Ligne(ligne))); continue; }
            sb.Append((char)c);
            string cur = sb.ToString();
            if (cur.EndsWith("Run it? [y/N] ")) { sb.Length = 0; band.BeginInvoke((Action)(() => Question(cur))); }
        }
        if (sb.Length > 0) { string rs = sb.ToString(); band.BeginInvoke((Action)(() => Ligne(rs))); }
    }

    // Les tokens viennent du journal JSONL de la session (evenements turn_done).
    void LireTokensRun() {
        if (jsonl == null || !File.Exists(jsonl)) return;
        try {
            using (FileStream fs = new FileStream(jsonl, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
                if (fs.Length <= jsonlPos) return;
                fs.Seek(jsonlPos, SeekOrigin.Begin);
                byte[] buf = new byte[fs.Length - jsonlPos]; int n = fs.Read(buf, 0, buf.Length); jsonlPos += n;
                string txt = reste + Encoding.UTF8.GetString(buf, 0, n);
                int last = txt.LastIndexOf('\n');
                if (last < 0) { reste = txt; return; }
                reste = txt.Substring(last + 1);
                foreach (string l in txt.Substring(0, last).Split('\n')) {
                    if (!l.Contains("\"turn_done\"")) continue;
                    Match a = Regex.Match(l, "\"input_tokens\": (\\d+)"), b = Regex.Match(l, "\"output_tokens\": (\\d+)");
                    if (a.Success) tokIn += long.Parse(a.Groups[1].Value);
                    if (b.Success) tokOut += long.Parse(b.Groups[1].Value);
                }
                MajBandeauTokens();
            }
        } catch { }
    }

    void Ligne(string l) {
        if (log != null) log.WriteLine(l);
        if (jsonl == null) { Match m = Regex.Match(l, "session (\\S+)"); if (m.Success && l.Contains("mode=")) jsonl = Path.Combine(Dir, "runs", m.Groups[1].Value + ".jsonl"); }
        string s = l;
        int b = s.IndexOf("] ");
        if (s.StartsWith("[") && b > 0) s = s.Substring(b + 2);
        if (s.StartsWith("cmd ")) {
            int sp = s.IndexOf("  "); string act = sp > 0 ? s.Substring(sp).Trim() : s;
            Afficher(null, "→  " + act, Ui.Texte);
            if ((act.StartsWith("type ") || act.StartsWith("press ") || act.StartsWith("open ") || act.StartsWith("done ")) && actionsRun.Count < 40) actionsRun.Add(Memoire.Court(act, 120));
        }
        else if (s.StartsWith("say: ")) { Afficher(null, s.Substring(5).Trim('"'), Color.FromArgb(150, 200, 255)); if (actionsRun.Count < 40) actionsRun.Add("said " + Memoire.Court(s.Substring(5), 160)); }
        else if (s.StartsWith("interrupted")) Afficher(null, "En pause : je reprends quand tu lâches souris et clavier...", Ui.Orange);
        else if (s.StartsWith("result:")) { resultatRun = s.Substring(7).Trim(); Afficher(null, "✓  " + resultatRun, Ui.Vert); }
        else if (s.StartsWith("error") || s.StartsWith("refusing") || s.Contains("Traceback")) Afficher(null, s, Color.FromArgb(255, 120, 120));
    }

    void Question(string brut) {
        if (log != null) log.WriteLine(brut);
        string q = brut.Replace("[confirm]", "").Replace("Run it? [y/N]", "").Trim();
        enQuestion = true;
        hk.Register(HK_OUI, 0, 0x0D);
        hk.Register(HK_NON, 0, 0x4E);
        Afficher("SkyCraft te demande  ·  ENTRÉE = oui   ·   N = non   (ne touche pas la souris)", q, Ui.Orange);
    }

    void Repondre(bool oui) {
        if (!enQuestion || proc == null) return;
        enQuestion = false;
        hk.Unregister(HK_OUI); hk.Unregister(HK_NON);
        try { proc.StandardInput.WriteLine(oui ? "y" : "n"); proc.StandardInput.Flush(); } catch { }
        if (log != null) log.WriteLine(oui ? "> oui" : "> non");
        Afficher(null, oui ? "OK, je continue..." : "Refusé, je cherche autrement...", Ui.Texte);
    }

    void Arreter() { arretUser = true; try { if (proc != null && !proc.HasExited) proc.Kill(); } catch { } }

    void Fini() {
        if (enQuestion) { enQuestion = false; hk.Unregister(HK_OUI); hk.Unregister(HK_NON); }
        tokTimer.Stop(); LireTokensRun();
        int code = -1; try { code = proc.ExitCode; } catch { }
        proc = null;
        long[] t = Reglages.LireTokens(); double[] d = Reglages.LirePrix();
        double c = Cout();
        Reglages.EcrireTokens(tokIn + tokOut, t[1] + tokIn + tokOut, Math.Max(c, 0), d[1] + Math.Max(c, 0));
        if (log != null) { log.WriteLine("exit=" + code + " tokens_in=" + tokIn + " tokens_out=" + tokOut + " cout_usd=" + c); log.Close(); log = null; }
        // Memoire : cette tache rejoint la conversation, la suivante la connaitra.
        List<string> der = actionsRun.Count > 12 ? actionsRun.GetRange(actionsRun.Count - 12, 12) : actionsRun;
        Memoire.Ajouter(new Echange { Tache = tacheCourante, Date = DateTime.Now.ToString("dd/MM HH:mm"), Actions = new List<string>(der),
            Resultat = resultatRun ?? (arretUser ? "arrêté par l'utilisateur avant la fin" : "terminé sans résumé (code " + code + ")") });
        MajConv();
        band.L1.Text = "SkyCraft  ·  terminé  ·  " + Ui.Court(tokIn) + " entrée + " + Ui.Court(tokOut) + " sortie  ·  " + Prix.TexteRun(specRun ?? Reglages.Spec(), c) + "  ·  Ctrl+Espace pour la suite";
        cacheTimer.Stop(); cacheTimer.Start();
    }
}
'@

try { [SkyCraftBarre]::Run(($env:SKYCRAFT_MONTRER -eq '1'), $ici) }
finally { $mutex.ReleaseMutex() }
