# Agente de captura para mapeamento de telas (BIaaS Agentes).
# Sem dependências: usa PowerShell 5.1 + .NET (UI Automation, System.Drawing).
#
# Observa cmd.json nesta pasta. Quando "id" muda, executa e grava status.json.
#   {"id":1,"acao":"capturar","nome":"01_tela_inicial"}
#       -> capturas\01_tela_inicial.png + capturas\01_arvore.txt
#   {"id":2,"acao":"estabilizar","nome":"05b_depois_login","timeout":60}
#       -> espera a tela parar de mudar, mede o tempo e captura
#   {"id":3,"acao":"janelas"}  -> lista janelas de topo no status.json
# Grava eventos.log com cada troca de janela ativa (para medir tempos).
# Nunca lê valores de campos (nada do que é digitado é gravado).
# Só registra o sistema que está sendo mapeado (-Processo = nome exato do programa,
# sem .exe; padrão contabil,dominio):
# o print é recortado nas janelas dele, só sai com uma janela dele em primeiro plano,
# e qualquer outra janela aberta no computador vira "<outra janela>" nos registros.

param([string]$Pasta, [string]$Processo = 'contabil,dominio')
$ErrorActionPreference = 'Continue'
$base   = if ($Pasta) { $Pasta } else { $PSScriptRoot }
New-Item -ItemType Directory -Force $base | Out-Null
$capDir = Join-Path $base 'capturas'
$cmdP   = Join-Path $base 'cmd.json'
$stP    = Join-Path $base 'status.json'
$evP    = Join-Path $base 'eventos.log'
New-Item -ItemType Directory -Force $capDir | Out-Null

$cs = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Automation;

public static class Cap {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll")] static extern int GetDlgCtrlID(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();

    public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString(); }
    public static string Cls(IntPtr h) { var sb = new StringBuilder(256); GetClassName(h, sb, 256); return sb.ToString(); }
    public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
    public static string Proc(uint pid) { try { return Process.GetProcessById((int)pid).ProcessName; } catch { return "?"; } }
    public static string Rect(IntPtr h) { RECT r; GetWindowRect(h, out r); return string.Format("({0},{1},{2},{3})", r.L, r.T, r.R, r.B); }
    public static string[] Alvos = new string[] { "contabil", "dominio" };
    public static bool EhAlvo(IntPtr h) {
        if (h == IntPtr.Zero) return false;
        string pn = Proc(Pid(h)).ToLower();
        foreach (var a in Alvos) if (a.Length > 0 && pn == a) return true;  // nome exato do programa
        return false;
    }
    public static string Info(IntPtr h) {
        if (!EhAlvo(h)) return "<outra janela>";
        uint pid = Pid(h);
        return string.Format("titulo='{0}' | classe='{1}' | proc={2} | pid={3} | hwnd=0x{4:X} | rect={5}",
            Title(h), Cls(h), Proc(pid), pid, h.ToInt64(), Rect(h));
    }
    public static string FgKey() { IntPtr h = GetForegroundWindow(); return Info(h); }
    public static IntPtr Fg() { return GetForegroundWindow(); }

    public static List<IntPtr> Tops() {
        var l = new List<IntPtr>();
        EnumWindows(delegate (IntPtr h, IntPtr p) { if (IsWindowVisible(h) && Title(h).Length > 0) l.Add(h); return true; }, IntPtr.Zero);
        return l;
    }
    public static string TopsText() {
        var sb = new StringBuilder();
        foreach (var h in Tops()) sb.AppendLine("- " + Info(h));
        return sb.ToString();
    }

    // Só a área das janelas do sistema mapeado, e só com uma delas em primeiro plano:
    // assim nenhuma outra janela do computador (e-mail, navegador) entra no print.
    static Bitmap Grab() {
        if (!EhAlvo(GetForegroundWindow()))
            throw new Exception("A janela em primeiro plano não é do sistema mapeado. Traga o sistema para a frente e peça a captura de novo.");
        int vx = GetSystemMetrics(76), vy = GetSystemMetrics(77), vw = GetSystemMetrics(78), vh = GetSystemMetrics(79);
        var rets = new List<Rectangle>();
        int l = int.MaxValue, tp = int.MaxValue, rr = int.MinValue, bb = int.MinValue;
        foreach (var h in Tops()) {
            if (!EhAlvo(h)) continue;
            RECT r; GetWindowRect(h, out r);
            if (r.L <= -30000) continue;  // minimizada
            int a = Math.Max(r.L, vx), b = Math.Max(r.T, vy), c = Math.Min(r.R, vx + vw), d = Math.Min(r.B, vy + vh);
            if (c <= a || d <= b) continue;
            rets.Add(new Rectangle(a, b, c - a, d - b));
            l = Math.Min(l, a); tp = Math.Min(tp, b); rr = Math.Max(rr, c); bb = Math.Max(bb, d);
        }
        if (rets.Count == 0) throw new Exception("Nenhuma janela do sistema mapeado est\u00e1 vis\u00edvel.");
        // Fundo preto; s\u00f3 o ret\u00e2ngulo de cada janela do sistema \u00e9 copiado (o espa\u00e7o
        // entre duas janelas dele fica preto).
        var bmp = new Bitmap(rr - l, bb - tp, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Black);
            foreach (var q in rets) g.CopyFromScreen(q.X, q.Y, q.X - l, q.Y - tp, q.Size);
        }
        if (!EhAlvo(GetForegroundWindow())) {
            bmp.Dispose();
            throw new Exception("Outra janela veio para a frente durante a captura. Pe\u00e7a a captura de novo.");
        }
        return bmp;
    }
    public static void Shot(string path) { using (var b = Grab()) b.Save(path, ImageFormat.Png); }

    static byte[] Thumb() {
        const int TW = 160, TH = 90;
        using (var b = Grab())
        using (var t = new Bitmap(TW, TH, PixelFormat.Format24bppRgb)) {
            using (var g = Graphics.FromImage(t)) { g.InterpolationMode = InterpolationMode.HighQualityBilinear; g.DrawImage(b, 0, 0, TW, TH); }
            var res = new byte[TW * TH];
            for (int j = 0; j < TH; j++) for (int i = 0; i < TW; i++) {
                var c = t.GetPixel(i, j); res[j * TW + i] = (byte)((c.R * 30 + c.G * 59 + c.B * 11) / 100);
            }
            return res;
        }
    }
    // Espera at 3 quadros seguidos praticamente iguais (ignora cursor piscando/relgio). Retorna ms; -1 se estourou.
    public static long Stabilize(int timeoutMs) {
        var sw = Stopwatch.StartNew();
        byte[] prev = Thumb(); int iguais = 0;
        while (sw.ElapsedMilliseconds < timeoutMs) {
            System.Threading.Thread.Sleep(500);
            byte[] cur = Thumb(); int dif = 0;
            for (int k = 0; k < cur.Length; k++) if (Math.Abs(cur[k] - prev[k]) > 40) dif++;
            prev = cur;
            if (dif < cur.Length / 200) { iguais++; if (iguais >= 2) return sw.ElapsedMilliseconds; } else iguais = 0;
        }
        return -1;
    }

    static string Q(string s) { return s == null ? "" : s.Replace("\r", " ").Replace("\n", " "); }

    static void WalkUia(AutomationElement e, int d, StringBuilder sb, ref int n, Stopwatch sw) {
        if (n >= 4000 || sw.ElapsedMilliseconds > 40000) return;
        n++;
        try {
            var c = e.Current;
            string nome = c.IsPassword ? "<senha>" : Q(c.Name);
            var r = c.BoundingRectangle;
            string rect = r.IsEmpty ? "(vazio)" : string.Format("({0},{1},{2},{3})", (int)r.Left, (int)r.Top, (int)r.Right, (int)r.Bottom);
            sb.AppendLine(new string(' ', d * 2) + string.Format("- tipo={0} | nome='{1}' | automation_id='{2}' | classe='{3}' | rect={4} | enabled={5}{6}",
                c.ControlType.ProgrammaticName.Replace("ControlType.", ""), nome, Q(c.AutomationId), Q(c.ClassName), rect, c.IsEnabled,
                c.IsPassword ? " | senha=True" : ""));
        } catch (Exception ex) { sb.AppendLine(new string(' ', d * 2) + "- (erro lendo n\u00f3: " + ex.Message + ")"); }
        try {
            string aid = e.Current.AutomationId ?? "";
            if (aid.StartsWith("menuStrip") && d > 0) {
                sb.AppendLine(new string(' ', (d + 1) * 2) + "- (itens do menu omitidos - ver 09c_arvore.txt)");
                return;
            }
        } catch { }
        var w = TreeWalker.ControlViewWalker;
        AutomationElement ch = null;
        try { ch = w.GetFirstChild(e); } catch { }
        while (ch != null) {
            WalkUia(ch, d + 1, sb, ref n, sw);
            try { ch = w.GetNextSibling(ch); } catch { ch = null; }
        }
    }
    public static string DumpUia(IntPtr h) {
        var sb = new StringBuilder(); int n = 0; var sw = Stopwatch.StartNew();
        try { WalkUia(AutomationElement.FromHandle(h), 0, sb, ref n, sw); }
        catch (Exception ex) { sb.AppendLine("(UIA indispon\u00edvel: " + ex.Message + ")"); }
        if (n >= 4000 || sw.ElapsedMilliseconds > 40000) sb.AppendLine(string.Format("... (truncado: {0} n\u00f3s, {1} ms)", n, sw.ElapsedMilliseconds));
        return sb.ToString();
    }

    static void WalkW32(IntPtr h, int d, StringBuilder sb, ref int n) {
        if (n >= 3000) return; n++;
        string cls = Cls(h), txt = Title(h);
        if (cls.ToLower().Contains("edit") && (GetWindowLong(h, -16) & 0x20) != 0) txt = "<senha>";
        sb.AppendLine(new string(' ', d * 2) + string.Format("- classe='{0}' | texto='{1}' | ctrl_id={2} | hwnd=0x{3:X} | rect={4} | visivel={5} | enabled={6}",
            cls, Q(txt), GetDlgCtrlID(h), h.ToInt64(), Rect(h), IsWindowVisible(h), IsWindowEnabled(h)));
        var filhos = new List<IntPtr>();
        EnumChildWindows(h, delegate (IntPtr c, IntPtr p) { if (GetParent(c) == h) filhos.Add(c); return true; }, IntPtr.Zero);
        foreach (var f in filhos) WalkW32(f, d + 1, sb, ref n);
    }
    // UIA com limite de tempo: com di\u00e1logo modal do PowerBuilder aberto a chamada pode travar
    public static string DumpUiaSafe(IntPtr h, int ms) {
        string res = null;
        var t = new System.Threading.Thread(delegate () { try { res = DumpUia(h); } catch (Exception ex) { res = "(erro UIA: " + ex.Message + ")"; } });
        t.IsBackground = true;
        t.Start();
        if (!t.Join(ms)) return "(UIA n\u00e3o respondeu em " + (ms / 1000) + " s - prov\u00e1vel di\u00e1logo modal aberto; use a se\u00e7\u00e3o WIN32)\r\n";
        return res;
    }

    public static string DumpW32(IntPtr h) { var sb = new StringBuilder(); int n = 0; WalkW32(h, 0, sb, ref n); return sb.ToString(); }

    public static string Arvore(string path) {
        IntPtr fg = GetForegroundWindow(); uint pid = Pid(fg);
        var sb = new StringBuilder();
        sb.AppendLine("# \u00c1rvore de controles - " + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff"));
        sb.AppendLine(); sb.AppendLine("## Janela ativa"); sb.AppendLine(Info(fg));
        sb.AppendLine(); sb.AppendLine("## Janelas de topo vis\u00edveis"); sb.Append(TopsText());
        // só janelas do sistema mapeado entram na árvore
        var alvos = new List<IntPtr>();
        if (EhAlvo(fg)) alvos.Add(fg);
        foreach (var t in Tops()) if (EhAlvo(t) && !alvos.Contains(t)) alvos.Add(t);
        foreach (var h in alvos) {
            sb.AppendLine(); sb.AppendLine(new string('=', 100));
            sb.AppendLine("## JANELA " + Info(h)); sb.AppendLine();
            sb.AppendLine("### WIN32 (pywinauto backend='win32')"); sb.Append(DumpW32(h));
            File.WriteAllText(path, sb.ToString(), new UTF8Encoding(false));
            sb.AppendLine(); sb.AppendLine("### UIA (mesma vis\u00e3o do pywinauto backend='uia')"); sb.Append(DumpUiaSafe(h, 15000));
        }
        File.WriteAllText(path, sb.ToString(), new UTF8Encoding(false));
        return Info(fg);
    }
}
'@

$refs = 'UIAutomationClient','UIAutomationTypes','WindowsBase','System.Drawing' |
    ForEach-Object { [Reflection.Assembly]::LoadWithPartialName($_).Location }
Add-Type -TypeDefinition $cs -ReferencedAssemblies $refs
[Cap]::SetProcessDPIAware() | Out-Null
[Cap]::Alvos = @($Processo.ToLower() -split ',' | ForEach-Object { $_.Trim() -replace '\.exe$', '' } | Where-Object { $_ })

function Agora { (Get-Date).ToString('yyyy-MM-dd HH:mm:ss.fff') }
function Gravar-Status($obj) {
    $json = $obj | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText($stP, $json, (New-Object Text.UTF8Encoding($false)))
}
function Capturar($nome) {
    $nn = ($nome -split '_')[0]
    $png = Join-Path $capDir ($nome + '.png')
    $txt = Join-Path $capDir ($nn + '_arvore.txt')
    [Cap]::Shot($png)
    $fg = [Cap]::Arvore($txt)
    @{ png = $png; arvore = $txt; janela_ativa = $fg }
}

Write-Host "Agente de captura iniciado em $base"
Write-Host "Sistema mapeado: $([Cap]::Alvos -join ', '). Outras janelas não são registradas."
Write-Host "Deixe esta janela aberta. Feche-a para encerrar."
$lastId = $null
if (Test-Path $cmdP) { try { $lastId = (Get-Content $cmdP -Raw -Encoding UTF8 | ConvertFrom-Json).id } catch {} }
Gravar-Status @{ agente = 'pronto'; inicio = (Agora); ultimo_id = $lastId }
$lastFg = ''
$scriptPath = $MyInvocation.MyCommand.Path
$scriptMtime = (Get-Item $scriptPath).LastWriteTime

while ($true) {
    if ((Get-Item $scriptPath).LastWriteTime -ne $scriptMtime) { Write-Host 'Script atualizado - reiniciando...'; exit 3 }
    try {
        $fgk = [Cap]::FgKey()
        if ($fgk -ne $lastFg) {
            $lastFg = $fgk
            [IO.File]::AppendAllText($evP, "$(Agora)`tjanela_ativa`t$fgk`r`n", (New-Object Text.UTF8Encoding($false)))
        }
        if (Test-Path $cmdP) {
            $cmd = $null
            try { $cmd = Get-Content $cmdP -Raw -Encoding UTF8 | ConvertFrom-Json } catch {}
            if ($cmd -and $cmd.id -ne $lastId) {
                $lastId = $cmd.id
                $sw = [Diagnostics.Stopwatch]::StartNew()
                Write-Host "$(Agora) comando id=$($cmd.id) acao=$($cmd.acao) nome=$($cmd.nome)"
                $st = @{ id = $cmd.id; recebido = (Agora); cmd = $cmd }
                try {
                    switch ($cmd.acao) {
                        'estabilizar' {
                            $to = if ($cmd.timeout) { [int]$cmd.timeout * 1000 } else { 60000 }
                            $ms = [Cap]::Stabilize($to)
                            $r = Capturar $cmd.nome
                            $r.tempo_ate_estabilizar_s = if ($ms -ge 0) { [math]::Round($ms / 1000, 2) } else { 'nao estabilizou' }
                            $st.resultado = $r
                        }
                        'janelas' { $st.resultado = @{ janela_ativa = [Cap]::FgKey(); janelas = [Cap]::TopsText() } }
                        default   { $st.resultado = Capturar $cmd.nome }
                    }
                    $st.ok = $true
                } catch {
                    $st.ok = $false; $st.erro = $_.ToString()
                }
                $st.duracao_s = [math]::Round($sw.Elapsed.TotalSeconds, 2)
                $st.concluido = (Agora)
                Gravar-Status $st
                Write-Host "$(Agora) $(if ($st.ok) {'ok'} else {'ERRO: ' + $st.erro}) ($($st.duracao_s)s)"
            }
        }
    } catch { Write-Host "erro no loop: $_" }
    Start-Sleep -Milliseconds 300
}
