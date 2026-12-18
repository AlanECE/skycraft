# SkyCraft : la barre Ctrl+Espace qui fait cliquer et taper une IA sur ton PC Windows
# (alternative gratuite et open source a OpenAI Skydive).
# https://github.com/AlanECE/skycraft (MIT) - moteur : Freefall https://github.com/walidboulanouar/freefall (MIT)
#  - Ctrl+Espace n'importe ou, tu tapes (ou dictes) ta tache, Tab = mode AUTO / MANUEL, Entree = go.
#  - Memoire : chaque conversation garde ce qui a deja ete fait ; la tache suivante reprend la ou l'agent
#    s'est arrete. « + Nouvelle » repart de zero, « Historique » rouvre une ancienne conversation.
#  - La poignee en bas au centre deplace la barre (le bandeau aussi) ; la position est retenue.
#  - Rouage : fournisseur (Anthropic / OpenAI / OpenRouter), cle API (chiffree par Windows, DPAPI), modele.
#  - L'agent tourne SANS terminal ; un bandeau (qui ne prend jamais le focus) montre ce qu'il fait + les tokens.
#  - MANUEL : quand il demande, Entree = oui, N = non (aucun clic : la souris l'interromprait).
#  - Ctrl+Espace pendant qu'il travaille = l'arreter. Echap deux fois marche aussi.
# Reglages : %LOCALAPPDATA%\SkyCraft (modele.txt, mode.txt, consignes.txt, tokens.txt, conversations\, runs\).
# Cles : %APPDATA%\SkyCraft (chiffrees pour ton compte Windows).
$ErrorActionPreference = 'Stop'
$mutex = New-Object System.Threading.Mutex($false, 'Local\SkyCraftCtrlEspace')
if (-not $mutex.WaitOne(0)) { exit }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing, System.Security, System.Web.Extensions
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing, System.Security, System.Web.Extensions -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

public static class Ui {
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);
    public static readonly Color Fond = Color.FromArgb(18, 18, 22);
    public static readonly Color Champ = Color.FromArgb(30, 30, 37);
    public static readonly Color Bord = Color.FromArgb(52, 52, 62);
    public static readonly Color Texte = Color.FromArgb(236, 236, 242);
    public static readonly Color Gris = Color.FromArgb(140, 140, 155);
    public static readonly Color Vert = Color.FromArgb(124, 224, 160);
    public static readonly Color Orange = Color.FromArgb(255, 200, 90);
    public static readonly Color Violet = Color.FromArgb(150, 130, 255);
    public static void Arrondir(Form f) {
        try { int v = 2; DwmSetWindowAttribute(f.Handle, 33, ref v, 4);      // coins arrondis Windows 11
              int dark = 1; DwmSetWindowAttribute(f.Handle, 20, ref dark, 4); } catch { }
    }
    public static GraphicsPath Rond(Rectangle r, int rad) {
        GraphicsPath p = new GraphicsPath(); int d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
    public static string Court(long n) {
        if (n >= 1000000) return (n / 1000000.0).ToString("0.0") + " M";
        if (n >= 1000) return (n / 1000.0).ToString("0.0") + " k";
        return n.ToString();
    }
}

// Pastille / bouton arrondi peint a la main.
public class Pastille : Control {
    public Color Remplissage = Ui.Champ, Contour = Ui.Bord; public int Rayon = 10;
    public Pastille() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; ForeColor = Ui.Texte; Font = new Font("Segoe UI Semibold", 9); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = Ui.Rond(r, Math.Min(Rayon, Height / 2))) {
            using (SolidBrush b = new SolidBrush(Remplissage)) e.Graphics.FillPath(b, p);
            using (Pen pen = new Pen(Contour)) e.Graphics.DrawPath(pen, p);
        }
        TextRenderer.DrawText(e.Graphics, Text, Font, r, ForeColor, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
    }
    protected override void OnTextChanged(EventArgs e) { base.OnTextChanged(e); Invalidate(); }
}

public class PanneauRond : Panel {
    public Color Remplissage = Ui.Champ, Contour = Ui.Bord; public int Rayon = 12;
    public PanneauRond() { DoubleBuffered = true; ResizeRedraw = true; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        e.Graphics.Clear(Parent != null ? Parent.BackColor : Ui.Fond);
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = Ui.Rond(r, Rayon)) {
            using (SolidBrush b = new SolidBrush(Remplissage)) e.Graphics.FillPath(b, p);
            using (Pen pen = new Pen(Contour)) e.Graphics.DrawPath(pen, p);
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

public class FenetreRonde : Form {
    public FenetreRonde() { FormBorderStyle = FormBorderStyle.None; BackColor = Ui.Fond; StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false; TopMost = true; DoubleBuffered = true; }
    protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); Ui.Arrondir(this); }
    // Deplacer la fenetre en la tirant par le fond.
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);
    public event Action Deplace;
    // Glisser la fenetre (bloque jusqu'au relachement de la souris), puis prevenir pour retenir la position.
    public void Glisser() { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); if (Deplace != null) Deplace(); }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); if (e.Button == MouseButtons.Left) Glisser(); }
}

// Poignee de glisser-deposer (en bas au centre) : on attrape, on deplace, la position est retenue.
public class Poignee : Control {
    public Poignee() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; Size = new Size(64, 14); Cursor = Cursors.SizeAll; }
    bool survol;
    protected override void OnMouseEnter(EventArgs e) { survol = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { survol = false; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        using (GraphicsPath p = Ui.Rond(new Rectangle(8, 4, Width - 17, 6), 3))
        using (SolidBrush b = new SolidBrush(survol ? Ui.Violet : Color.FromArgb(78, 78, 92))) e.Graphics.FillPath(b, p);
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
        Size = new Size(780, 86); Opacity = 0.96;
        Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Location = new Point(wa.X + (wa.Width - Width) / 2, wa.Bottom - Height - 24);
        L1 = new Label(); L1.ForeColor = Ui.Gris; L1.Font = new Font("Segoe UI", 9); L1.Location = new Point(18, 10); L1.Size = new Size(480, 18);
        L3 = new Label(); L3.ForeColor = Ui.Violet; L3.Font = new Font("Segoe UI Semibold", 9); L3.Location = new Point(420, 10); L3.Size = new Size(316, 18); L3.TextAlign = ContentAlignment.TopRight;
        L2 = new Label(); L2.ForeColor = Ui.Texte; L2.Font = new Font("Segoe UI Semibold", 12.5f); L2.Location = new Point(18, 32); L2.Size = new Size(744, 30); L2.AutoEllipsis = true;
        Croix = new Label(); Croix.Text = "✕"; Croix.ForeColor = Color.FromArgb(255, 150, 160); Croix.Font = new Font("Segoe UI Symbol", 11);
        Croix.Size = new Size(28, 24); Croix.Location = new Point(Width - 36, 6); Croix.TextAlign = ContentAlignment.MiddleCenter; Croix.Cursor = Cursors.Hand;
        Poignee g = new Poignee(); g.Location = new Point((Width - g.Width) / 2, 69);
        Controls.Add(L1); Controls.Add(L2); Controls.Add(L3); Controls.Add(Croix); Controls.Add(g);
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
    public static string NomLisible(string spec) {
        string f = Fournisseur(spec), m = Modele(spec);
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
        if (!string.IsNullOrEmpty(Environment.GetEnvironmentVariable(EnvCle[i]))) return "Clé trouvée dans les variables d'environnement (" + EnvCle[i] + ")";
        return "Aucune clé : colle-la ci-dessus";
    }
    public static double[] LirePrix() {
        string p = Path.Combine(Dir, "tokens.txt");
        double[] t = new double[2];
        System.Globalization.CultureInfo ci = System.Globalization.CultureInfo.InvariantCulture;
        if (File.Exists(p)) { string[] s = File.ReadAllText(p).Trim().Split(' '); if (s.Length == 4) { double.TryParse(s[2], System.Globalization.NumberStyles.Float, ci, out t[0]); double.TryParse(s[3], System.Globalization.NumberStyles.Float, ci, out t[1]); } }
        return t;
    }
    public static long[] LireTokens() {
        string p = Path.Combine(Dir, "tokens.txt");
        long[] t = new long[2];
        if (File.Exists(p)) { string[] s = File.ReadAllText(p).Trim().Split(' '); if (s.Length >= 2) { long.TryParse(s[0], out t[0]); long.TryParse(s[1], out t[1]); } }
        return t;   // [derniere tache, total]
    }
    public static void EcrireTokens(long derniere, long total, double prixDerniere, double prixTotal) {
        System.Globalization.CultureInfo ci = System.Globalization.CultureInfo.InvariantCulture;
        File.WriteAllText(Path.Combine(Dir, "tokens.txt"), derniere + " " + total + " " + prixDerniere.ToString("R", ci) + " " + prixTotal.ToString("R", ci));
    }
}

public static class Prix {
    // [entree, sortie] en $ par token, ou null si inconnu.
    public static double[] Pour(string spec) {
        string f = Reglages.Fournisseur(spec), m = Reglages.Modele(spec);
        string id = f == "openrouter" ? m : f == "anthropic" ? "anthropic/" + m.Replace("-5-5", "-5.5") : "openai/" + m;
        string cache = Path.Combine(Reglages.Dir, "prix-cache.json");
        string json = null;
        try {
            if (!File.Exists(cache) || (DateTime.Now - File.GetLastWriteTime(cache)).TotalHours > 24) {
                System.Net.ServicePointManager.SecurityProtocol = (System.Net.SecurityProtocolType)3072;
                using (System.Net.WebClient wc = new System.Net.WebClient()) { wc.Encoding = Encoding.UTF8; json = wc.DownloadString("https://openrouter.ai/api/v1/models"); }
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
        System.Globalization.CultureInfo ci = System.Globalization.CultureInfo.InvariantCulture;
        return new double[] { double.Parse(a.Groups[1].Value, ci), double.Parse(b.Groups[1].Value, ci) };
    }
    public static string Texte(double d) {
        if (d < 0) return "prix ?";
        if (d == 0) return "0 $";
        if (d < 0.01) return "≈ " + d.ToString("0.0000") + " $";
        return "≈ " + d.ToString("0.00") + " $";
    }
}

public class FenetreReglages : FenetreRonde {
    ComboBox cbF, cbM; TextBox txtCle; Label etat;
    public bool Ok;
    Label Etiquette(string t, int y) { Label l = new Label(); l.Text = t; l.ForeColor = Ui.Gris; l.Font = new Font("Segoe UI", 9); l.Location = new Point(24, y); l.AutoSize = true; Controls.Add(l); return l; }
    public FenetreReglages(Form parent) {
        Size = new Size(540, 330);
        Location = new Point(parent.Left + (parent.Width - Width) / 2, parent.Bottom + 12);
        Label titre = new Label(); titre.Text = "Réglages de Freefall"; titre.ForeColor = Ui.Texte; titre.Font = new Font("Segoe UI Semibold", 13);
        titre.Location = new Point(22, 16); titre.AutoSize = true; Controls.Add(titre);

        string spec = Reglages.Spec();
        Etiquette("Fournisseur", 62);
        cbF = new ComboBox(); cbF.DropDownStyle = ComboBoxStyle.DropDownList; cbF.FlatStyle = FlatStyle.Flat;
        cbF.BackColor = Ui.Champ; cbF.ForeColor = Ui.Texte; cbF.Font = new Font("Segoe UI", 11); cbF.Location = new Point(24, 82); cbF.Width = 492;
        cbF.Items.AddRange(Reglages.NomsFournisseurs); Controls.Add(cbF);

        Etiquette("Clé API (laisser vide pour garder l'actuelle)", 124);
        txtCle = new TextBox(); txtCle.UseSystemPasswordChar = true; txtCle.BorderStyle = BorderStyle.FixedSingle;
        txtCle.BackColor = Ui.Champ; txtCle.ForeColor = Ui.Texte; txtCle.Font = new Font("Segoe UI", 11); txtCle.Location = new Point(24, 144); txtCle.Width = 492;
        Controls.Add(txtCle);
        etat = new Label(); etat.ForeColor = Ui.Vert; etat.Font = new Font("Segoe UI", 8.5f); etat.Location = new Point(24, 174); etat.AutoSize = true; Controls.Add(etat);

        Etiquette("Modèle (liste ou nom exact)", 200);
        cbM = new ComboBox(); cbM.DropDownStyle = ComboBoxStyle.DropDown; cbM.FlatStyle = FlatStyle.Flat;
        cbM.BackColor = Ui.Champ; cbM.ForeColor = Ui.Texte; cbM.Font = new Font("Segoe UI", 11); cbM.Location = new Point(24, 220); cbM.Width = 492;
        Controls.Add(cbM);

        cbF.SelectedIndexChanged += delegate {
            string f = Reglages.Fournisseurs[cbF.SelectedIndex];
            cbM.Items.Clear(); cbM.Items.AddRange(Reglages.Modeles(f));
            cbM.Text = f == Reglages.Fournisseur(spec) ? Reglages.Modele(spec) : Reglages.Modeles(f)[0];
            etat.Text = Reglages.EtatCle(f); etat.ForeColor = etat.Text.StartsWith("Aucune") ? Ui.Orange : Ui.Vert;
        };
        cbF.SelectedIndex = Math.Max(0, Array.IndexOf(Reglages.Fournisseurs, Reglages.Fournisseur(spec)));

        Pastille ok = new Pastille(); ok.Text = "Enregistrer"; ok.Remplissage = Color.FromArgb(88, 70, 220); ok.Contour = Color.FromArgb(120, 100, 255);
        ok.Size = new Size(130, 36); ok.Location = new Point(386, 272); ok.Cursor = Cursors.Hand; ok.Click += delegate { Enregistrer(); };
        Pastille annuler = new Pastille(); annuler.Text = "Annuler"; annuler.Size = new Size(100, 36); annuler.Location = new Point(276, 272);
        annuler.Cursor = Cursors.Hand; annuler.Click += delegate { Close(); };
        Controls.Add(ok); Controls.Add(annuler);
        KeyPreview = true;
        KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); else if (e.KeyCode == Keys.Return) { e.SuppressKeyPress = true; Enregistrer(); } };
    }
    void Enregistrer() {
        string f = Reglages.Fournisseurs[cbF.SelectedIndex];
        string m = cbM.Text.Trim();
        if (m.Length == 0) { etat.Text = "Choisis un modèle"; etat.ForeColor = Ui.Orange; return; }
        if (txtCle.Text.Trim().Length > 0) Reglages.SauverCle(f, txtCle.Text.Trim());
        Reglages.EcrireSpec(f + ":" + m);
        Ok = true; Close();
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
        Size = new Size(parent.Width, 66 + Math.Max(1, L.Count) * 44 + 14);
        Location = new Point(parent.Left, parent.Bottom + 10);
        Label t = new Label(); t.Text = "Historique des conversations"; t.ForeColor = Ui.Texte; t.Font = new Font("Segoe UI Semibold", 12);
        t.Location = new Point(20, 16); t.AutoSize = true; Controls.Add(t);
        Pastille x = new Pastille(); x.Text = "✕"; x.Font = new Font("Segoe UI Symbol", 11); x.Size = new Size(36, 30); x.Location = new Point(Width - 56, 12);
        x.Remplissage = Color.FromArgb(44, 26, 30); x.Contour = Color.FromArgb(90, 44, 52); x.ForeColor = Color.FromArgb(255, 150, 160); x.Cursor = Cursors.Hand;
        x.Click += delegate { Close(); }; Controls.Add(x);
        if (L.Count == 0) {
            Label v = new Label(); v.Text = "Aucune conversation enregistrée pour l'instant."; v.ForeColor = Ui.Gris; v.Font = new Font("Segoe UI", 10);
            v.Location = new Point(20, 64); v.AutoSize = true; Controls.Add(v);
        }
        for (int i = 0; i < L.Count; i++) {
            Conversation c = L[i];
            Pastille p = new Pastille(); p.Size = new Size(Width - 40, 36); p.Location = new Point(20, 60 + i * 44); p.Cursor = Cursors.Hand;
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

    HotkeyWin hk; FenetreRonde saisie; TextBox box; Pastille pMode, pModele, pRouage, pNouvelle, pHisto; Label lblTokens, lblConv; Bandeau band;
    string tacheCourante, resultatRun; List<string> actionsRun = new List<string>(); bool arretUser;
    Process proc; bool manuel; bool enQuestion; StreamWriter log;
    System.Windows.Forms.Timer cacheTimer, tokTimer;
    string jsonl; long jsonlPos; string reste = ""; long tokIn, tokOut; double[] prix; bool bandFerme;

    public static void Run(bool montrer) { new SkyCraftBarre().Start(montrer); }

    void LireMode() { string f = Path.Combine(Dir, "mode.txt"); manuel = File.Exists(f) && File.ReadAllText(f).Trim().ToLower() == "manuel"; }
    void EcrireMode() { File.WriteAllText(Path.Combine(Dir, "mode.txt"), manuel ? "manuel" : "auto"); }
    void MajMode() {
        pMode.Text = manuel ? "●  MANUEL  ·  il te demande" : "●  AUTO  ·  il accepte seul";
        pMode.ForeColor = manuel ? Ui.Orange : Ui.Vert;
        pMode.Remplissage = manuel ? Color.FromArgb(52, 40, 18) : Color.FromArgb(20, 48, 32);
        pMode.Contour = manuel ? Color.FromArgb(110, 84, 30) : Color.FromArgb(40, 100, 64);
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

        saisie = new FenetreRonde(); saisie.Text = "SkyCraft"; saisie.Size = new Size(780, 214);
        Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Point? pb = Reglages.LirePos("barre");
        saisie.Location = pb.HasValue ? pb.Value : new Point(wa.X + (wa.Width - saisie.Width) / 2, wa.Y + 60);
        saisie.Deplace += delegate { Reglages.SauverPos("barre", saisie.Location); };

        PictureBox logo = new PictureBox(); logo.Size = new Size(26, 26); logo.Location = new Point(18, 14); logo.SizeMode = PictureBoxSizeMode.Zoom;
        try { string lp = Path.Combine(Dir, "skycraft-64.png"); if (File.Exists(lp)) logo.Image = Image.FromFile(lp); } catch { }
        Label titre = new Label(); titre.Text = "SkyCraft"; titre.ForeColor = Ui.Texte; titre.Font = new Font("Segoe UI Semibold", 12);
        titre.Location = new Point(48, 14); titre.AutoSize = true;
        Label point = new Label(); point.Text = "●"; point.ForeColor = Ui.Violet; point.Font = new Font("Segoe UI", 9); point.Location = new Point(132, 19); point.AutoSize = true;

        pRouage = new Pastille(); pRouage.Text = "⚙"; pRouage.Font = new Font("Segoe UI Symbol", 13); pRouage.Size = new Size(36, 30);
        Pastille pFermer = new Pastille(); pFermer.Text = "✕"; pFermer.Font = new Font("Segoe UI Symbol", 11); pFermer.Size = new Size(36, 30);
        pFermer.Location = new Point(saisie.Width - 20 - 36, 12); pFermer.Cursor = Cursors.Hand; pFermer.Click += delegate { saisie.Hide(); };
        pFermer.Remplissage = Color.FromArgb(44, 26, 30); pFermer.Contour = Color.FromArgb(90, 44, 52); pFermer.ForeColor = Color.FromArgb(255, 150, 160);
        saisie.Controls.Add(pFermer);
        pRouage.Location = new Point(pFermer.Left - 8 - 36, 12); pRouage.Cursor = Cursors.Hand; pRouage.Click += delegate { OuvrirReglages(); };
        pModele = new Pastille(); pModele.ForeColor = Color.FromArgb(200, 200, 215); pModele.Size = new Size(300, 30);
        pModele.Location = new Point(pRouage.Left - 8 - 300, 12); pModele.Cursor = Cursors.Hand; pModele.Click += delegate { OuvrirReglages(); };

        PanneauRond champ = new PanneauRond(); champ.Location = new Point(20, 54); champ.Size = new Size(740, 50);
        box = new TextBox(); box.Font = new Font("Segoe UI", 14); box.BackColor = Ui.Champ; box.ForeColor = Ui.Texte;
        box.BorderStyle = BorderStyle.None; box.Location = new Point(16, 13); box.Width = 708; box.AcceptsTab = true;
        champ.Controls.Add(box);

        pMode = new Pastille(); pMode.Size = new Size(210, 28); pMode.Location = new Point(20, 118); pMode.Cursor = Cursors.Hand;
        pMode.Click += delegate { manuel = !manuel; EcrireMode(); MajMode(); box.Focus(); };
        Label aide = new Label(); aide.Text = "Tab mode · Entrée lancer · Échap fermer"; aide.ForeColor = Ui.Gris;
        aide.Font = new Font("Segoe UI", 8.5f); aide.Location = new Point(240, 124); aide.AutoSize = true;
        lblTokens = new Label(); lblTokens.ForeColor = Ui.Violet; lblTokens.Font = new Font("Segoe UI Semibold", 9);
        lblTokens.Size = new Size(300, 20); lblTokens.Location = new Point(saisie.Width - 20 - 300, 123); lblTokens.TextAlign = ContentAlignment.TopRight;

        // Memoire : la conversation en cours, « + Nouvelle » et « Historique ».
        lblConv = new Label(); lblConv.ForeColor = Ui.Gris; lblConv.Font = new Font("Segoe UI", 9); lblConv.AutoEllipsis = true;
        lblConv.Location = new Point(20, 158); lblConv.Size = new Size(500, 20);
        pHisto = new Pastille(); pHisto.Text = "Historique"; pHisto.Size = new Size(108, 26); pHisto.Location = new Point(saisie.Width - 20 - 108, 154); pHisto.Cursor = Cursors.Hand;
        pHisto.Click += delegate { OuvrirHistorique(); };
        pNouvelle = new Pastille(); pNouvelle.Text = "+ Nouvelle"; pNouvelle.Size = new Size(108, 26); pNouvelle.Location = new Point(pHisto.Left - 8 - 108, 154); pNouvelle.Cursor = Cursors.Hand;
        pNouvelle.ForeColor = Ui.Violet; pNouvelle.Click += delegate { Memoire.Nouvelle(); MajConv(); box.Focus(); };
        Poignee grip = new Poignee(); grip.Location = new Point((saisie.Width - grip.Width) / 2, 194);

        saisie.Controls.AddRange(new Control[] { logo, titre, point, pRouage, pModele, champ, pMode, aide, lblTokens, lblConv, pNouvelle, pHisto, grip });
        box.KeyDown += OnBoxKey;
        MajMode(); MajModele(); MajTokens(); MajConv();

        band = new Bandeau();
        Point? pd = Reglages.LirePos("bandeau"); if (pd.HasValue) band.Location = pd.Value;
        band.Deplace += delegate { Reglages.SauverPos("bandeau", band.Location); };
        band.Croix.Click += delegate { bandFerme = true; band.Hide(); };
        cacheTimer = new System.Windows.Forms.Timer(); cacheTimer.Interval = 7000;
        cacheTimer.Tick += delegate { cacheTimer.Stop(); if (proc == null) band.Hide(); };
        tokTimer = new System.Windows.Forms.Timer(); tokTimer.Interval = 700; tokTimer.Tick += delegate { LireTokensRun(); };
        if (montrer) {
            System.Windows.Forms.Timer t0 = new System.Windows.Forms.Timer(); t0.Interval = 300;
            t0.Tick += delegate { t0.Stop(); MontrerBarre(); };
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
        lblConv.ForeColor = Color.FromArgb(185, 170, 255);
    }

    void OuvrirHistorique() {
        FenetreHistorique h = new FenetreHistorique(saisie);
        h.ShowDialog(saisie);
        if (h.Choix != null) Memoire.Ouvrir(h.Choix);
        MajConv(); saisie.Activate(); box.Focus();
    }

    void OuvrirReglages() {
        FenetreReglages r = new FenetreReglages(saisie);
        r.ShowDialog(saisie);
        if (r.Ok) MajModele();
        saisie.Activate(); box.Focus();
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
    void MajBandeauTokens() { band.L3.Text = Ui.Court(tokIn + tokOut) + " tokens  ·  " + Prix.Texte(Cout()); }

    void Lancer(string tache) {
        string spec = Reglages.Spec();
        string f = Reglages.Fournisseur(spec);
        string PY = TrouverPython();
        bandFerme = false;
        if (PY == null) {
            Afficher("SkyCraft  ·  moteur introuvable", "Le moteur Freefall n'est pas installé : relance install.ps1 (voir le README).", Color.FromArgb(255, 120, 120));
            cacheTimer.Stop(); cacheTimer.Start(); return;
        }
        if (!Reglages.ACle(f)) {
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
        tacheCourante = tache; resultatRun = null; actionsRun = new List<string>(); arretUser = false;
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
        band.L1.Text = "SkyCraft  ·  terminé  ·  " + Ui.Court(tokIn) + " entrée + " + Ui.Court(tokOut) + " sortie  ·  " + Prix.Texte(c) + "  ·  Ctrl+Espace pour la suite";
        cacheTimer.Stop(); cacheTimer.Start();
    }
}
'@

try { [SkyCraftBarre]::Run($env:SKYCRAFT_MONTRER -eq '1') }
finally { $mutex.ReleaseMutex() }
