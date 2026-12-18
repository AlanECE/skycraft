// SkyCraft-Setup.exe : installe SkyCraft (et le moteur Freefall si besoin) avec une interface qui explique l'outil.
// Compile par installer/build.ps1 (csc .NET Framework 4, C# 5). Les fichiers de SkyCraft sont embarques en ressources.
// SkyCraft-Setup.exe /demo [/auto] : rejoue l'installation sans rien toucher (pour les captures ; /auto clique tout seul).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.Management;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("SkyCraft - installation")]
[assembly: AssemblyProduct("SkyCraft")]
[assembly: AssemblyDescription("L'IA qui utilise ton ordinateur à ta place, gratuite et open source (alternative à OpenAI Skydive)")]
[assembly: AssemblyCompany("iAlan")]
[assembly: AssemblyCopyright("MIT - github.com/AlanECE/skycraft")]
[assembly: AssemblyVersion("1.1.0.0")]
[assembly: AssemblyFileVersion("1.1.0.0")]

static class P {
    public const string Version = "1.1.0";
    public static readonly Color Fond = Color.FromArgb(14, 13, 19), Haut = Color.FromArgb(34, 28, 56), Champ = Color.FromArgb(27, 26, 36), Bord = Color.FromArgb(56, 52, 74);
    public static readonly Color Texte = Color.FromArgb(242, 240, 250), Gris = Color.FromArgb(150, 147, 170), Violet = Color.FromArgb(150, 130, 255), Rose = Color.FromArgb(255, 110, 200), Vert = Color.FromArgb(124, 224, 160);
    [DllImport("gdi32.dll")] static extern IntPtr AddFontMemResourceEx(IntPtr pb, uint cb, IntPtr pdv, ref uint pcFonts);
    static PrivateFontCollection pfc = new PrivateFontCollection(); static FontFamily reg, semi, med;
    public static byte[] Res(string nom) {
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(nom)) {
            if (s == null) return null; MemoryStream m = new MemoryStream(); s.CopyTo(m); return m.ToArray();
        }
    }
    public static void Polices() {
        foreach (string n in new string[] { "Figtree-Regular.ttf", "Figtree-Medium.ttf", "Figtree-SemiBold.ttf", "Figtree-Bold.ttf" }) {
            byte[] b = Res(n); if (b == null) continue;
            IntPtr m = Marshal.AllocCoTaskMem(b.Length); Marshal.Copy(b, 0, m, b.Length);
            pfc.AddMemoryFont(m, b.Length); uint c = 0; AddFontMemResourceEx(m, (uint)b.Length, IntPtr.Zero, ref c);
        }
        foreach (FontFamily f in pfc.Families) { string n = f.Name.ToLower(); if (n.Contains("semibold")) semi = f; else if (n.Contains("medium")) med = f; else if (n == "figtree") reg = f; }
    }
    public static Font F(float t) { return reg != null ? new Font(reg, t) : new Font("Segoe UI", t); }
    public static Font Moyen(float t) { return med != null ? new Font(med, t) : F(t); }
    public static Font Demi(float t) { return semi != null ? new Font(semi, t) : new Font("Segoe UI Semibold", t); }
    public static Font Gras(float t) { return reg != null ? new Font(reg, t, FontStyle.Bold) : new Font("Segoe UI", t, FontStyle.Bold); }
    public static GraphicsPath Rond(Rectangle r, int rad) {
        GraphicsPath p = new GraphicsPath(); int d = Math.Max(2, rad * 2);
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure(); return p;
    }
    public static Label Etiq(Control parent, string t, int x, int y, Font f, Color c) {
        Label l = new Label(); l.Text = t; l.Font = f; l.ForeColor = c; l.BackColor = Color.Transparent; l.Location = new Point(x, y); l.AutoSize = true; parent.Controls.Add(l); return l;
    }
    public static Label Para(Control parent, string t, int x, int y, int w, Font f, Color c) {
        Label l = Etiq(parent, t, x, y, f, c); l.MaximumSize = new Size(w, 0); return l;
    }
}

class Bouton : Control {
    public Color Remplissage = P.Champ, Contour = P.Bord, Survol = Color.Empty; bool dessus;
    public Bouton() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor | ControlStyles.ResizeRedraw, true);
        BackColor = Color.Transparent; ForeColor = P.Texte; Font = P.Demi(11); Cursor = Cursors.Hand; }
    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); dessus = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); dessus = false; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias; Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        Color f = dessus ? (Survol != Color.Empty ? Survol : ControlPaint.Light(Remplissage, 0.2f)) : Remplissage;
        using (GraphicsPath p = P.Rond(r, Height / 2)) { using (SolidBrush b = new SolidBrush(f)) e.Graphics.FillPath(b, p); using (Pen pen = new Pen(Contour)) e.Graphics.DrawPath(pen, p); }
        TextRenderer.DrawText(e.Graphics, Text, Font, r, ForeColor, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
    }
    protected override void OnTextChanged(EventArgs e) { base.OnTextChanged(e); Invalidate(); }
}

class Case : Control {
    public bool Coche = true;
    public Case(string t) { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; Text = t; Font = P.F(10.5f); ForeColor = P.Texte; Cursor = Cursors.Hand; Size = new Size(360, 26); }
    protected override void OnClick(EventArgs e) { base.OnClick(e); Coche = !Coche; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias; Rectangle b = new Rectangle(1, 4, 18, 18);
        using (GraphicsPath p = P.Rond(b, 5)) {
            using (SolidBrush br = new SolidBrush(Coche ? Color.FromArgb(108, 86, 240) : P.Champ)) e.Graphics.FillPath(br, p);
            using (Pen pen = new Pen(Coche ? P.Violet : P.Bord)) e.Graphics.DrawPath(pen, p);
        }
        if (Coche) using (Pen pen = new Pen(Color.White, 2.2f)) e.Graphics.DrawLines(pen, new Point[] { new Point(5, 13), new Point(9, 17), new Point(16, 8) });
        TextRenderer.DrawText(e.Graphics, Text, Font, new Point(28, 3), ForeColor);
    }
}

class Barre : Control {
    public double Valeur;
    public Barre() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor, true); BackColor = Color.Transparent; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias; Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = P.Rond(r, Height / 2)) using (SolidBrush b = new SolidBrush(P.Champ)) e.Graphics.FillPath(b, p);
        int w = (int)(Math.Max(0, Math.Min(1, Valeur)) * (Width - 1)); if (w < Height) return;
        Rectangle f = new Rectangle(0, 0, w, Height - 1);
        using (GraphicsPath p = P.Rond(f, Height / 2)) using (LinearGradientBrush lb = new LinearGradientBrush(new Rectangle(0, 0, Width, Height), P.Violet, P.Rose, 0f)) e.Graphics.FillPath(lb, p);
    }
}

class Fenetre : Form {
    bool demo; Image logo; Panel page; Label lblEtape, lblDiapoTitre, lblDiapoTexte; Barre barre; Case cDemarrage, cBureau, cLancer; Panel points;
    int diapo; System.Windows.Forms.Timer minuteur; string erreur;
    static readonly string[][] Diapos = {
        new string[] { "Ctrl + Espace, n'importe où", "La barre s'ouvre par-dessus n'importe quelle application. Tu écris (ou dictes) ce que tu veux, Entrée, et c'est parti." },
        new string[] { "Il voit ton écran, clique et tape", "SkyCraft regarde l'écran comme toi : il ouvre les sites, clique, remplit les formulaires et les tableaux, jusqu'à ce que ce soit fait." },
        new string[] { "Il se souvient de la conversation", "La tâche suivante reprend là où il s'est arrêté. « + Nouvelle » repart de zéro, « Historique » rouvre une ancienne conversation." },
        new string[] { "Modèle local 100 % gratuit", "Dans le rouage, choisis un modèle local : SkyCraft analyse ta carte graphique, l'héberge automatiquement sur ta machine, et ton écran ne quitte jamais ton PC." },
        new string[] { "Ou les meilleurs modèles en ligne", "Avec une clé OpenRouter, Anthropic ou OpenAI : les plus précis, souvent quelques centimes par tâche. Ta clé reste chiffrée sur ton PC." },
        new string[] { "Tu gardes la main", "Mode MANUEL : il te demande avant chaque action. Ctrl + Espace pendant une tâche : tout s'arrête immédiatement." },
    };

    public Fenetre(bool demo, bool auto) {
        this.demo = demo;
        if (auto) { System.Windows.Forms.Timer ta = new System.Windows.Forms.Timer(); ta.Interval = 1500; ta.Tick += delegate { ta.Stop(); Installation(); }; ta.Start(); }
        Text = "Installer SkyCraft"; FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.CenterScreen; Size = new Size(860, 540);
        BackColor = P.Fond; DoubleBuffered = true; Font = P.F(10);
        byte[] ic = P.Res("skycraft.ico"); if (ic != null) Icon = new Icon(new MemoryStream(ic));
        byte[] lg = P.Res("skycraft-256.png"); if (lg != null) logo = Image.FromStream(new MemoryStream(lg));
        page = new Panel(); page.Location = new Point(0, 0); page.Size = Size; page.BackColor = Color.Transparent; Controls.Add(page);
        minuteur = new System.Windows.Forms.Timer(); minuteur.Interval = 4800; minuteur.Tick += delegate { diapo = (diapo + 1) % Diapos.Length; MontrerDiapo(); };
        Accueil();
    }
    protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); using (GraphicsPath p = P.Rond(new Rectangle(0, 0, Width, Height), 24)) Region = new Region(p); }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        using (LinearGradientBrush b = new LinearGradientBrush(ClientRectangle, P.Haut, P.Fond, 90f)) g.FillRectangle(b, ClientRectangle);
        using (GraphicsPath halo = new GraphicsPath()) {
            halo.AddEllipse(-160, -220, 620, 520);
            using (PathGradientBrush pb = new PathGradientBrush(halo)) { pb.CenterColor = Color.FromArgb(70, 124, 92, 255); pb.SurroundColors = new Color[] { Color.FromArgb(0, 124, 92, 255) }; g.FillPath(pb, halo); }
        }
        using (GraphicsPath p = P.Rond(new Rectangle(1, 1, Width - 3, Height - 3), 23))
        using (LinearGradientBrush lb = new LinearGradientBrush(ClientRectangle, Color.FromArgb(170, 150, 130, 255), Color.FromArgb(120, 255, 110, 200), 25f))
        using (Pen pen = new Pen(lb, 1.6f)) g.DrawPath(pen, p);
    }
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);
    void Glisser(object s, MouseEventArgs e) { if (e.Button == MouseButtons.Left) { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); } }

    void Vider() {
        page.Controls.Clear(); page.MouseDown -= Glisser; page.MouseDown += Glisser;
        Label x = P.Etiq(page, "✕", Width - 46, 14, new Font("Segoe UI Symbol", 12), P.Gris); x.Cursor = Cursors.Hand; x.Click += delegate { if (minuteur.Enabled && erreur == null) return; Close(); };
    }
    PictureBox Logo(int x, int y, int taille) {
        PictureBox pb = new PictureBox(); pb.Image = logo; pb.SizeMode = PictureBoxSizeMode.Zoom; pb.Size = new Size(taille, taille); pb.Location = new Point(x, y); pb.BackColor = Color.Transparent;
        page.Controls.Add(pb); return pb;
    }

    void Accueil() {
        Vider();
        Logo(48, 44, 76);
        P.Etiq(page, "SkyCraft", 136, 46, P.Gras(30), P.Texte);
        P.Etiq(page, "L'IA qui utilise ton ordinateur à ta place.", 139, 98, P.Moyen(13), Color.FromArgb(206, 196, 255));
        P.Etiq(page, "Gratuite, open source, sur Windows  ·  version " + P.Version, 140, 124, P.F(10), P.Gris);
        string[][] cartes = {
            new string[] { "Ctrl + Espace", "Tu écris ta tâche, il la fait : il voit l'écran, clique et tape." },
            new string[] { "100 % gratuit en local", "Un modèle hébergé automatiquement sur ta machine, ou ta clé API." },
            new string[] { "Tu gardes la main", "Mode MANUEL et arrêt immédiat avec Ctrl + Espace." } };
        for (int i = 0; i < 3; i++) {
            Panel c = new CartePanel(); c.Location = new Point(48 + i * 258, 176); c.Size = new Size(244, 128); page.Controls.Add(c);
            P.Etiq(c, cartes[i][0], 18, 18, P.Demi(12.5f), P.Texte);
            P.Para(c, cartes[i][1], 18, 50, 210, P.F(10), P.Gris);
        }
        cDemarrage = new Case("Lancer SkyCraft avec Windows"); cDemarrage.Location = new Point(50, 330); page.Controls.Add(cDemarrage);
        cBureau = new Case("Créer un raccourci sur le Bureau"); cBureau.Location = new Point(50, 362); page.Controls.Add(cBureau);
        P.Para(page, "Installé dans ton dossier utilisateur, sans droits administrateur. Le moteur open source Freefall est installé s'il manque : Windows te demandera ton accord une fois. Licence MIT.",
            50, 410, 520, P.F(9.5f), P.Gris);
        Bouton go = new Bouton(); go.Text = "Installer SkyCraft"; go.Size = new Size(210, 50); go.Location = new Point(Width - 48 - 210, 420);
        go.Remplissage = Color.FromArgb(96, 74, 236); go.Contour = Color.FromArgb(140, 118, 255); go.Survol = Color.FromArgb(116, 94, 252); go.Font = P.Demi(12);
        go.Click += delegate { Installation(); }; page.Controls.Add(go);
        Label src = P.Etiq(page, "github.com/AlanECE/skycraft", Width - 48 - 210, 482, P.F(9), P.Gris); src.Cursor = Cursors.Hand;
        src.Click += delegate { try { Process.Start("https://github.com/AlanECE/skycraft"); } catch { } };
    }

    void Installation() {
        bool demarrage = cDemarrage.Coche, bureau = cBureau.Coche;
        Vider();
        Logo(48, 40, 44);
        P.Etiq(page, "Installation de SkyCraft", 102, 46, P.Gras(18), P.Texte);
        lblEtape = P.Etiq(page, "Préparation…", 50, 112, P.Moyen(11), Color.FromArgb(206, 196, 255));
        barre = new Barre(); barre.Location = new Point(50, 142); barre.Size = new Size(Width - 100, 12); page.Controls.Add(barre);
        Panel carte = new CartePanel(); carte.Location = new Point(50, 190); carte.Size = new Size(Width - 100, 230); page.Controls.Add(carte);
        P.Etiq(carte, "PENDANT CE TEMPS…", 28, 24, P.Demi(9), P.Violet);
        lblDiapoTitre = P.Etiq(carte, "", 28, 52, P.Gras(20), P.Texte);
        lblDiapoTexte = P.Para(carte, "", 30, 100, Width - 170, P.F(12), Color.FromArgb(206, 204, 222));
        points = new Panel(); points.Location = new Point(28, 190); points.Size = new Size(200, 14); points.BackColor = Color.Transparent; points.Paint += DessinerPoints; carte.Controls.Add(points);
        diapo = 0; MontrerDiapo(); minuteur.Start();
        new Thread(() => Installer(demarrage, bureau)) { IsBackground = true }.Start();
    }
    void MontrerDiapo() { lblDiapoTitre.Text = Diapos[diapo][0]; lblDiapoTexte.Text = Diapos[diapo][1]; points.Invalidate(); }
    void DessinerPoints(object s, PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        for (int i = 0; i < Diapos.Length; i++) {
            Rectangle r = i == diapo ? new Rectangle(i * 18, 3, 26, 8) : new Rectangle(i * 18 + (i > diapo ? 10 : 0), 3, 8, 8);
            using (GraphicsPath p = P.Rond(r, 4)) using (SolidBrush b = new SolidBrush(i == diapo ? P.Violet : P.Bord)) e.Graphics.FillPath(b, p);
        }
    }
    void Etape(string t, double v) { try { BeginInvoke((Action)(() => { lblEtape.Text = t; barre.Valeur = v; barre.Invalidate(); })); } catch { } }

    // ---- L'installation proprement dite ----
    // SKYCRAFT_DIR_TEST : installe dans un dossier de test (raccourcis dans ce dossier, aucun processus arrete, cle de registre « SkyCraftTest »).
    static string DirTest { get { return Environment.GetEnvironmentVariable("SKYCRAFT_DIR_TEST"); } }
    static bool Test { get { return !string.IsNullOrEmpty(DirTest); } }
    static string Dir { get { return Test ? DirTest : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SkyCraft"); } }
    static string TrouverPython() {
        foreach (string b in new string[] { Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
                                             Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs") }) {
            if (string.IsNullOrEmpty(b)) continue; string p = Path.Combine(b, @"Freefall\brain\python\python.exe"); if (File.Exists(p)) return p;
        }
        return null;
    }
    void Installer(bool demarrage, bool bureau) {
        try {
            if (demo) { string[] e = { "Arrêt de l'ancienne version…", "Copie de SkyCraft…", "Téléchargement du moteur Freefall (31 Mo)…", "Vérification de l'empreinte SHA-256…", "Installation du moteur…", "Raccourcis…" };
                for (int i = 0; i < e.Length; i++) { Etape(e[i], (i + 1.0) / (e.Length + 1)); Thread.Sleep(2600); } Etape("Terminé", 1); Thread.Sleep(600); BeginInvoke((Action)(() => Fin(demarrage))); return; }
            Etape("Arrêt de l'ancienne version…", 0.05); if (!Test) ArreterAnciennes();
            Etape("Copie de SkyCraft…", 0.15); Copier();
            string py = TrouverPython();
            if (py == null) { Moteur(); py = TrouverPython(); if (py == null) throw new Exception("le moteur Freefall est installé, mais son cerveau Python est introuvable"); }
            Etape("Réglages du moteur…", 0.82); ConfigMoteur();
            Etape("Raccourcis…", 0.9); Raccourcis(demarrage, bureau); Desinstallation();
            Etape("Terminé", 1); Thread.Sleep(500);
            BeginInvoke((Action)(() => Fin(demarrage)));
        } catch (Exception ex) { erreur = ex.Message; BeginInvoke((Action)Echec); }
    }
    static void ArreterAnciennes() {
        try {
            using (ManagementObjectSearcher s = new ManagementObjectSearcher("SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name='powershell.exe'"))
                foreach (ManagementObject o in s.Get()) {
                    string cl = Convert.ToString(o["CommandLine"]) ?? "";
                    if (cl.IndexOf("skycraft.ps1", StringComparison.OrdinalIgnoreCase) >= 0 || cl.IndexOf("barre-freefall.ps1", StringComparison.OrdinalIgnoreCase) >= 0)
                        try { Process.GetProcessById(Convert.ToInt32(o["ProcessId"])).Kill(); } catch { }
                }
        } catch { }
        Thread.Sleep(600);
    }
    static void Ecrire(string nomRes, string dest, bool siAbsent) {
        if (siAbsent && File.Exists(dest)) return;
        byte[] b = P.Res(nomRes); if (b == null) throw new Exception("fichier manquant dans l'installeur : " + nomRes);
        Directory.CreateDirectory(Path.GetDirectoryName(dest)); File.WriteAllBytes(dest, b);
    }
    static void Copier() {
        Directory.CreateDirectory(Path.Combine(Dir, "runs"));
        Ecrire("skycraft.ps1", Path.Combine(Dir, "skycraft.ps1"), false);
        Ecrire("uninstall.ps1", Path.Combine(Dir, "uninstall.ps1"), false);
        Ecrire("skycraft-64.png", Path.Combine(Dir, "skycraft-64.png"), false);
        Ecrire("skycraft.ico", Path.Combine(Dir, "skycraft.ico"), false);
        Ecrire("LICENSE", Path.Combine(Dir, "LICENSE.txt"), false);
        Ecrire("consignes.txt", Path.Combine(Dir, "consignes.txt"), true);
        foreach (string f in new string[] { "Figtree-Regular.ttf", "Figtree-Medium.ttf", "Figtree-SemiBold.ttf", "Figtree-Bold.ttf", "OFL.txt" })
            Ecrire(f, Path.Combine(Dir, "fonts", f), false);
    }
    void Moteur() {
        const string rel = "https://github.com/walidboulanouar/freefall/releases/download/v0.3.0/", msiNom = "Freefall-windows-x64.msi";
        string tmp = Path.Combine(Path.GetTempPath(), "skycraft-install"); Directory.CreateDirectory(tmp);
        string msi = Path.Combine(tmp, msiNom);
        ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
        Etape("Téléchargement du moteur Freefall (31 Mo)…", 0.22);
        using (WebClient wc = new WebClient()) {
            wc.DownloadProgressChanged += (s, e) => Etape("Téléchargement du moteur Freefall… " + e.ProgressPercentage + " %", 0.22 + 0.4 * e.ProgressPercentage / 100.0);
            Exception err = null; ManualResetEvent fin = new ManualResetEvent(false);
            wc.DownloadFileCompleted += (s, e) => { err = e.Error; fin.Set(); };
            wc.DownloadFileAsync(new Uri(rel + msiNom), msi); fin.WaitOne();
            if (err != null) throw new Exception("téléchargement du moteur impossible : " + err.Message);
        }
        Etape("Vérification de l'empreinte SHA-256…", 0.64);
        string sommes; using (WebClient wc = new WebClient()) sommes = wc.DownloadString(rel + "SHA256SUMS");
        string attendu = null;
        foreach (string l in sommes.Split('\n')) if (l.Contains(msiNom)) { attendu = l.Trim().Split(new char[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries)[0].ToLower(); break; }
        string recu; using (SHA256 h = SHA256.Create()) using (FileStream f = File.OpenRead(msi)) recu = BitConverter.ToString(h.ComputeHash(f)).Replace("-", "").ToLower();
        if (attendu == null || attendu != recu) { try { File.Delete(msi); } catch { } throw new Exception("empreinte SHA-256 différente : moteur supprimé, installation arrêtée"); }
        Etape("Installation du moteur (accepte la demande de Windows)…", 0.7);
        ProcessStartInfo psi = new ProcessStartInfo("msiexec.exe", "/i \"" + msi + "\" /qb /norestart"); psi.Verb = "runas"; psi.UseShellExecute = true;
        Process p; try { p = Process.Start(psi); } catch (System.ComponentModel.Win32Exception) { throw new Exception("installation du moteur annulée (il faut accepter la demande de Windows)"); }
        p.WaitForExit();
        if (p.ExitCode == 1602) throw new Exception("installation du moteur annulée");
        if (p.ExitCode != 0 && p.ExitCode != 3010) throw new Exception("l'installeur du moteur a renvoyé le code " + p.ExitCode);
    }
    static void ConfigMoteur() {
        string cfg = Test ? Path.Combine(Dir, "config.toml") : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), @".config\freefall\config.toml");
        Ecrire("config.toml", cfg, true);
    }
    static void Lien(string chemin, string cible, string args, string dossier, string icone) {
        Type t = Type.GetTypeFromProgID("WScript.Shell"); object sh = Activator.CreateInstance(t);
        object lnk = t.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, sh, new object[] { chemin });
        Type lt = lnk.GetType();
        lt.InvokeMember("TargetPath", BindingFlags.SetProperty, null, lnk, new object[] { cible });
        lt.InvokeMember("Arguments", BindingFlags.SetProperty, null, lnk, new object[] { args });
        lt.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, lnk, new object[] { dossier });
        lt.InvokeMember("WindowStyle", BindingFlags.SetProperty, null, lnk, new object[] { 7 });
        lt.InvokeMember("IconLocation", BindingFlags.SetProperty, null, lnk, new object[] { icone });
        lt.InvokeMember("Description", BindingFlags.SetProperty, null, lnk, new object[] { "SkyCraft (Ctrl+Espace)" });
        lt.InvokeMember("Save", BindingFlags.InvokeMethod, null, lnk, null);
    }
    static string Ps { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe"); } }
    static string ArgsBarre { get { return "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Path.Combine(Dir, "skycraft.ps1") + "\""; } }
    static void Raccourcis(bool demarrage, bool bureau) {
        string ico = Path.Combine(Dir, "skycraft.ico");
        string prog = Environment.GetFolderPath(Environment.SpecialFolder.Programs), dem = Environment.GetFolderPath(Environment.SpecialFolder.Startup), bur = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        if (Test) { prog = dem = bur = Path.Combine(Dir, "raccourcis"); Directory.CreateDirectory(prog); }
        Lien(Path.Combine(prog, "SkyCraft.lnk"), Ps, ArgsBarre, Dir, ico);
        string st = Path.Combine(dem, Test ? "SkyCraft-demarrage.lnk" : "SkyCraft.lnk");
        if (demarrage) Lien(st, Ps, ArgsBarre, Dir, ico); else if (File.Exists(st)) File.Delete(st);
        if (bureau) Lien(Path.Combine(bur, Test ? "SkyCraft-bureau.lnk" : "SkyCraft.lnk"), Ps, ArgsBarre, Dir, ico);
    }
    static void Desinstallation() {
        using (RegistryKey k = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\" + (Test ? "SkyCraftTest" : "SkyCraft"))) {
            k.SetValue("DisplayName", "SkyCraft"); k.SetValue("DisplayVersion", P.Version); k.SetValue("Publisher", "iAlan");
            k.SetValue("DisplayIcon", Path.Combine(Dir, "skycraft.ico")); k.SetValue("InstallLocation", Dir);
            k.SetValue("URLInfoAbout", "https://github.com/AlanECE/skycraft");
            k.SetValue("UninstallString", "\"" + Ps + "\" -NoProfile -ExecutionPolicy Bypass -File \"" + Path.Combine(Dir, "uninstall.ps1") + "\"");
            k.SetValue("NoModify", 1, RegistryValueKind.DWord); k.SetValue("NoRepair", 1, RegistryValueKind.DWord); k.SetValue("EstimatedSize", 1200, RegistryValueKind.DWord);
        }
    }

    void Fin(bool demarrage) {
        minuteur.Stop(); Vider();
        Logo(Width / 2 - 52, 54, 104);
        Label t = P.Etiq(page, "SkyCraft est prêt", 0, 178, P.Gras(26), P.Texte); t.Left = (Width - t.PreferredWidth) / 2;
        Label s = P.Etiq(page, "Appuie sur Ctrl + Espace, n'importe où, et dis-lui ce qu'il doit faire.", 0, 230, P.Moyen(12.5f), Color.FromArgb(206, 196, 255)); s.Left = (Width - s.PreferredWidth) / 2;
        Label c = P.Para(page, "Le rouage ⚙ choisit le modèle (local 100 % gratuit, ou clé API). Le « ? » explique tout et liste les modèles installés. Pour désinstaller : Paramètres Windows > Applications > SkyCraft.", 0, 270, 600, P.F(10.5f), P.Gris);
        c.Left = (Width - Math.Min(600, c.PreferredWidth)) / 2; c.TextAlign = ContentAlignment.TopCenter;
        cLancer = new Case("Lancer SkyCraft maintenant"); cLancer.Location = new Point(Width / 2 - 120, 360); cLancer.Size = new Size(260, 26); page.Controls.Add(cLancer);
        Bouton ok = new Bouton(); ok.Text = "Terminer"; ok.Size = new Size(200, 50); ok.Location = new Point(Width / 2 - 100, 410);
        ok.Remplissage = Color.FromArgb(96, 74, 236); ok.Contour = Color.FromArgb(140, 118, 255); ok.Survol = Color.FromArgb(116, 94, 252); ok.Font = P.Demi(12);
        ok.Click += delegate { if (cLancer.Coche && !demo && !Test) Lancer(); Close(); }; page.Controls.Add(ok);
        if (Test) { System.Windows.Forms.Timer tf = new System.Windows.Forms.Timer(); tf.Interval = 1500; tf.Tick += delegate { tf.Stop(); Close(); }; tf.Start(); }
    }
    static void Lancer() {
        ProcessStartInfo p = new ProcessStartInfo(Ps, ArgsBarre); p.UseShellExecute = false; p.CreateNoWindow = true; p.WorkingDirectory = Dir;
        p.EnvironmentVariables["SKYCRAFT_MONTRER"] = "1"; Process.Start(p);
    }
    void Echec() {
        minuteur.Stop(); Vider();
        P.Etiq(page, "L'installation n'a pas abouti", 50, 60, P.Gras(22), P.Texte);
        P.Para(page, erreur ?? "erreur inconnue", 52, 120, Width - 110, P.F(12), Color.FromArgb(255, 150, 160));
        P.Para(page, "Tu peux réessayer, ou installer depuis PowerShell : irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex", 52, 200, Width - 110, P.F(10.5f), P.Gris);
        Bouton r = new Bouton(); r.Text = "Réessayer"; r.Size = new Size(170, 46); r.Location = new Point(Width - 48 - 170, 440);
        r.Remplissage = Color.FromArgb(96, 74, 236); r.Contour = Color.FromArgb(140, 118, 255); r.Click += delegate { erreur = null; Accueil(); }; page.Controls.Add(r);
        Bouton f = new Bouton(); f.Text = "Fermer"; f.Size = new Size(130, 46); f.Location = new Point(r.Left - 12 - 130, 440); f.Click += delegate { Close(); }; page.Controls.Add(f);
    }
}

class CartePanel : Panel {
    public CartePanel() { DoubleBuffered = true; BackColor = Color.Transparent; ResizeRedraw = true; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias; Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = P.Rond(r, 18)) {
            using (SolidBrush b = new SolidBrush(Color.FromArgb(150, 24, 22, 34))) e.Graphics.FillPath(b, p);
            using (Pen pen = new Pen(Color.FromArgb(70, 150, 130, 255))) e.Graphics.DrawPath(pen, p);
        }
    }
}

static class Programme {
    [STAThread]
    static void Main(string[] args) {
        Application.EnableVisualStyles(); Application.SetCompatibleTextRenderingDefault(false);
        P.Polices();
        bool demo = Array.Exists(args, a => a.Equals("/demo", StringComparison.OrdinalIgnoreCase));
        bool auto = Array.Exists(args, a => a.Equals("/auto", StringComparison.OrdinalIgnoreCase));
        Application.Run(new Fenetre(demo, auto));
    }
}
