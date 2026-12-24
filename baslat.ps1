# Rida (uzlastirma programi) baslatici: guncellemeyi kontrol eder, programi acar.
param([switch]$Kur)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$BASE = 'https://musabbukey-creator.github.io/uzlastirma/'
$SIMGE = 'simge_62c67870.ico'
$AD = 'Rida'
$dir = Join-Path $env:LOCALAPPDATA 'UzlastirmaOfisi'
$html = Join-Path $dir 'index.html'
$surumDosya = Join-Path $dir 'surum.txt'
New-Item -ItemType Directory -Force $dir | Out-Null
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

function Mesaj($metin, $baslik) {
  try { Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show($metin, $baslik) } catch { Write-Host $metin }
}
# Guncelleme guvenligi: surum.json yayinci anahtariyla imzalidir (RSA-SHA256). Imza bu dosyaya gomulu
# acik anahtarlardan biriyle dogrulanmazsa guncelleme REDDEDILIR. Her dosya once ".yeni" adiyla iner, SHA-256
# ozeti imzali listedekiyle tutmazsa atilir; eski surum calismaya devam eder. Onceki program index_onceki.html.
$ACIK = @(@('w2UyeFHNfvlaPOQgaL9AKkJrhgOMh8ZWDkak5rWk8mG93HkpfZW6UkFnphX1HZI9RRZ1R3fx/ES+a+WgPSKEyo2yw5QoOK4jYjlQvY76oyZNS4I/wO46UMx+apAqzqY2A9QSBJ9IjgoqQTyEp/JH0K49wnEOJGcW0EwOjvmhv0HtIuNxGe56TNnMxsnAmbnH5VB+T/wCGgUTMbqqpJ2GOObw0EMf6Uo31Gg1SEUlbXC7cj2xEXqvydz0MJwOipl+T/mV01XSqBkbNYOUwBtROD8bGh/4SggEEt2hwEU4vQ8MQJNnN+eHi2eyC5G+FM5N2SSTgonZUjtjCcJsEMXAqCRAZXs4CO/DU6fCRtVHKSPfKYPOOIWSbNkzF4WVWAwQJCR1Yl4AMH7xZ+wu5qGM83NkSLjTUYg6eoJDp2gqmxDVxQOSNs8x+jxrd5MXnTokNWRhHsB5C06W5ebqWLMkHFhltmg9mZGwOaIU3J9pfOLUNIlw2c0G8tPAEJ9vjn1v', 'AQAB'), @('p48pxvM4+CRlQOctHfFPl3LQBAJ4p4BCWORp+AF7MO9s58H9ahFoQ4SGuaGDJyccHgf7mffC3ENJeVjuPYsvUNImBth/Ne/GiLkoI3+CiGTr59UOtdO6rovoxvSAe5byFWl65lRUHfUvMNyc7Ky1Abz+L2QGrwv4Q1f6KKDYSwyrIwhRHEFOAsCykpJK4TB2V+vmn7QTCNX/1wA1dLvuYsYb/AkYuS/IVBEWRvOF1xxXixFf5he4IpP1Bkd2jGQL21d7y9CP6U/nkDpfhJQyzU71FZT3zGVrjCegK1a3NmswbuqoBIg9JNFV4lbUWIzEvmlAVxQdUzt/jrfjnIJU1+3fQjs5f9D2nNUjBcP6N5nMNDIWxnb7f4gcbyuw9wI45HBtEGDPv/zBJExrvHBFQ7WNLBEUoWtcvxcOI+5KF+/p4dqwdiUf0MInQako6WhlJm25IzAB+eFit4okdgntL+CxrDFji1UYAvjjXuO2BPGab5rgv9CiqL9rxClwPGN/', 'AQAB'))
$SIMGEOZET = ''
function Ozet($yol) { (Get-FileHash -LiteralPath $yol -Algorithm SHA256).Hash.ToLower() }
function ImzaDogru($metin, $imza) {
  $veri = [Text.Encoding]::UTF8.GetBytes($metin)
  $sig = [Convert]::FromBase64String($imza)
  foreach ($a in $ACIK) {
    try {
      $p = New-Object Security.Cryptography.RSAParameters
      $p.Modulus = [Convert]::FromBase64String($a[0]); $p.Exponent = [Convert]::FromBase64String($a[1])
      $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
      $rsa.ImportParameters($p)
      if ($rsa.VerifyData($veri, 'SHA256', $sig)) { return $true }
    } catch {}
    try {
      $r2 = [Security.Cryptography.RSA]::Create(); $r2.ImportParameters($p)
      if ($r2.VerifyData($veri, $sig, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) { return $true }
    } catch {}
  }
  return $false
}
function Indir($rel, $hedef, $iz, $beklenen) {
  $tmp = "$hedef.yeni"
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
  Invoke-WebRequest -UseBasicParsing -Uri ($BASE + $rel + '?v=' + $iz) -OutFile $tmp -TimeoutSec 300
  if ($beklenen -and ((Ozet $tmp) -ne $beklenen)) { Remove-Item -LiteralPath $tmp -Force; throw ($rel + ' bozuk indi (ozet tutmadi).') }
  return $tmp
}
function Zaman($s) { $m = [regex]::Match([string]$s, '\+(\d{12})$'); if ($m.Success) { [int64]$m.Groups[1].Value } else { [int64]0 } }

# Guncelleme
try {
  $j = Invoke-RestMethod -UseBasicParsing -Uri ($BASE + 'surum.json?t=' + [DateTime]::UtcNow.Ticks) -TimeoutSec $(if ($Kur) { 30 } else { 6 })
  $yerel = ''
  if (Test-Path $surumDosya) { $yerel = (Get-Content $surumDosya -Raw).Trim() }
  if ($j.surum -and (($j.surum -ne $yerel) -or -not (Test-Path $html))) {
    $d = $j.dosyalar
    if (-not $d -or -not $j.imza) { throw 'Guncelleme imzasiz, reddedildi.' }
    $metin = 'rida-guncelleme-v1' + "`n" + $j.surum + "`n" + 'index.html=' + $d.'index.html' + "`n" + 'baslat.ps1=' + $d.'baslat.ps1' + "`n" + 'uzlastirma.ico=' + $d.'uzlastirma.ico' + "`n" + 'simge=' + $d.simge + "`n"
    if (-not (ImzaDogru $metin $j.imza)) { throw 'Guncelleme imzasi dogrulanamadi, reddedildi.' }
    if ((Test-Path $html) -and ((Zaman $j.surum) -lt (Zaman $yerel))) { throw 'Eski bir surum gonderildi, reddedildi.' }
    if ($Kur) { Write-Host "Program indiriliyor (yaklasik 10 MB)..." }
    $tHtml = Indir 'index.html' $html $j.surum $d.'index.html'
    $tIco = Indir 'uzlastirma.ico' (Join-Path $dir 'uzlastirma.ico') $j.surum $d.'uzlastirma.ico'
    $tBas = Indir 'baslat.ps1' (Join-Path $dir 'baslat.ps1') $j.surum $d.'baslat.ps1'
    if (Test-Path $html) { Copy-Item -LiteralPath $html -Destination (Join-Path $dir 'index_onceki.html') -Force }
    Move-Item -Force $tHtml $html
    Move-Item -Force $tIco (Join-Path $dir 'uzlastirma.ico')
    Move-Item -Force $tBas (Join-Path $dir 'baslat.ps1')
    $SIMGEOZET = [string]$d.simge
    Set-Content -Path $surumDosya -Value $j.surum -Encoding ASCII
  }
} catch {
  if (-not (Test-Path $html)) {
    Mesaj ("Program indirilemedi. Internet baglantinizi kontrol edip tekrar deneyin.`n`n" + $_.Exception.Message) $AD
    exit 1
  }
}

# Simge: adi icerige gore degisir (Windows simge onbellegi eski resmi gostermesin)
$ikon = Join-Path $dir $SIMGE
if ((-not (Test-Path $ikon)) -and $SIMGEOZET) { try { $tS = Indir $SIMGE $ikon 'x' $SIMGEOZET; Move-Item -Force $tS $ikon } catch {} }
if (-not (Test-Path $ikon)) { $ikon = Join-Path $dir 'uzlastirma.ico' }
$ikonYeri = $ikon + ',0'
# Var olan kisayollar (yalniz bu baslaticiyi acanlar): yeni simge ve yeni ad.
# Eski "Uzlastirma Ofisi" adli kisayollar "Rida" olur; ayni adda baska bir programin kisayolu varsa "Rida (Guncel)".
if (-not $Kur) {
  try {
    $sh0 = New-Object -ComObject WScript.Shell
    foreach ($yer in @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'))) {
      Get-ChildItem -Path $yer -Filter '*.lnk' -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Uzla*' -or $_.Name -like ($AD + '*') } | ForEach-Object {
        $k = $sh0.CreateShortcut($_.FullName)
        if ($k.Arguments -like '*baslat.ps1*') {
          if ($k.IconLocation -ne $ikonYeri -or $k.Description -ne $AD) { $k.IconLocation = $ikonYeri; $k.Description = $AD; $k.Save() }
          if ($_.Name -like 'Uzla*') {
            $hedef = Join-Path $yer ($AD + '.lnk')
            if (Test-Path $hedef) { $h = $sh0.CreateShortcut($hedef); if ($h.Arguments -notlike '*baslat.ps1*') { $hedef = Join-Path $yer ($AD + ' (Guncel).lnk') } }
            if (Test-Path $hedef) { Remove-Item -LiteralPath $_.FullName -Force } else { Rename-Item -LiteralPath $_.FullName -NewName (Split-Path $hedef -Leaf) }
          }
        }
      }
    }
    # gorev cubuguna sabitlenmis kisayolun yalniz simgesi yenilenir (adina dokunulmaz)
    $pin = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
    Get-ChildItem -Path $pin -Filter '*.lnk' -ErrorAction SilentlyContinue | ForEach-Object {
      $k = $sh0.CreateShortcut($_.FullName)
      if ($k.Arguments -like '*baslat.ps1*' -and $k.IconLocation -ne $ikonYeri) { $k.IconLocation = $ikonYeri; $k.Save() }
    }
  } catch {}
}

# Kurulum: masaustu ve Baslat menusu simgesi
if ($Kur) {
  $ad = $AD
  $ps = 'powershell.exe'
  if ($env:SystemRoot) { $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' }
  try { $sh = New-Object -ComObject WScript.Shell } catch { $sh = $null }
  if ($sh) {
  $yerler = @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'))
  foreach ($yer in $yerler) {
    try {
      $yol = Join-Path $yer ($ad + '.lnk')
      if (Test-Path $yol) {
        $eski = $sh.CreateShortcut($yol)
        if ($eski.Arguments -notlike '*baslat.ps1*') { $yol = Join-Path $yer ($ad + ' (Guncel).lnk') }
      }
      $lnk = $sh.CreateShortcut($yol)
      $lnk.TargetPath = $ps
      $lnk.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $dir 'baslat.ps1') + '"'
      $lnk.WorkingDirectory = $dir
      $lnk.IconLocation = $ikonYeri
      $lnk.Description = $ad
      $lnk.WindowStyle = 7
      $lnk.Save()
    } catch {}
  }
  }
}

function Yardimci-Kur {
  $yd = Join-Path $env:LOCALAPPDATA 'UzlastirmaOfisi\yardimci'
  if (-not (Test-Path -LiteralPath $yd)) { New-Item -ItemType Directory -Force -Path $yd | Out-Null }
  $exe = Join-Path $yd 'UzlastirmaAc.exe'
  $kaynak = @'
// Rida (Uzlastirma Ofisi) belge acici. Kullanicinin bilgisayarinda yardimci_kur.ps1 ile derlenir (C# 5, .NET Framework 4).
// Tarayicidaki program "uzlastirma-ofisi:" baglantisiyla cagirir:
//   uzlastirma-ofisi:ac?kok=<kimlik>&yol=<kayit klasorune gore yol>&n=<istek no>[&p=<tam yol ipucu>]
//   komutlar: ac (belgeyi varsayilan programla ac), klasor (klasoru Dosya Gezgini'nde ac), bul (kayit klasorunu bul), ping
// Yalniz isaret dosyasi (uzlastirma-ofisi-kok.css) bulunan kayit klasorunun icindeki belgeleri acar.
// Sonucu ayni klasordeki durum.js dosyasina yazar; program bu dosyayi okuyarak acilip acilmadigini anlar.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Rida")]
[assembly: AssemblyDescription("Rida belge a\u00e7\u0131c\u0131")]
[assembly: AssemblyProduct("Rida")]
[assembly: AssemblyCompany("Rida")]
[assembly: AssemblyVersion("1.1.0.0")]
[assembly: AssemblyFileVersion("1.1.0.0")]

static class UzlAc
{
    const int SURUM = 1;
    const string ISARET = "uzlastirma-ofisi-kok.css";
    static readonly string[] UZANTI = { ".docx", ".doc", ".udf", ".pdf", ".rtf", ".odt", ".xlsx", ".xls", ".txt" };
    static string Dizin = "";

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool DeleteFileW(string yol);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFileW(string ad, uint erisim, uint paylasim, IntPtr guvenlik, uint olustur, uint bayrak, IntPtr sablon);
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int pid);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool bagla);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr sonra, int x, int y, int cx, int cy, uint bayrak);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    delegate bool PencereIsle(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(PencereIsle f, IntPtr l);

    [STAThread]
    static int Main(string[] args)
    {
        try { Dizin = Path.GetDirectoryName(Application.ExecutablePath); } catch { Dizin = AppDomain.CurrentDomain.BaseDirectory; }
        string ham = args.Length > 0 ? args[0] : "";
        string komut;
        Dictionary<string, string> q = Ayristir(ham, out komut);
        string n = Al(q, "n"), kok = Al(q, "kok"), yol = Al(q, "yol"), ipucu = Al(q, "p");
        Dictionary<string, string> kokler = KoklerOku();
        string hata = "", acilan = "", oneAd = "", oneSinif = null, oneSurec = null;
        bool ok = false;
        try
        {
            if (komut == "" || komut == "ping") { ok = true; }
            else
            {
                if (!GuvenliKimlik(kok)) throw new Exception("Kay\u0131t klas\u00f6r\u00fcn\u00fcn kimli\u011fi gelmedi.");
                string kokYol = KokBul(kok, ipucu, yol, kokler);
                if (kokYol == null) throw new Exception("Kay\u0131t klas\u00f6r\u00fc bu bilgisayarda bulunamad\u0131.");
                kokler[kok] = kokYol;
                KoklerYaz(kokler);
                if (komut == "bul") { ok = true; acilan = kokYol; }
                else if (komut == "ac")
                {
                    string hedef = Birlestir(kokYol, yol);
                    string uz = Path.GetExtension(hedef).ToLowerInvariant();
                    if (Array.IndexOf(UZANTI, uz) < 0) throw new Exception("Bu t\u00fcr dosya a\u00e7\u0131lmaz: " + uz);
                    for (int i = 0; i < 40 && !File.Exists(hedef); i++) Thread.Sleep(250);
                    if (!File.Exists(hedef)) throw new Exception("Belge bulunamad\u0131: " + hedef);
                    // tarayicinin koydugu "internetten geldi" isaretini kaldir: Word korumali gorunumde acmasin
                    IsaretKaldir(hedef);
                    try { AllowSetForegroundWindow(-1); } catch { }
                    ProcessStartInfo psi = new ProcessStartInfo(hedef);
                    psi.UseShellExecute = true;
                    psi.WindowStyle = ProcessWindowStyle.Normal;
                    Process.Start(psi);
                    acilan = hedef;
                    ok = true;
                    oneAd = Path.GetFileNameWithoutExtension(hedef);
                    if (uz == ".docx" || uz == ".doc" || uz == ".rtf") oneSurec = "WINWORD";
                }
                else if (komut == "klasor")
                {
                    string hedef = Birlestir(kokYol, yol);
                    if (!Directory.Exists(hedef)) throw new Exception("Klas\u00f6r bulunamad\u0131: " + hedef);
                    try { AllowSetForegroundWindow(-1); } catch { }
                    ProcessStartInfo psi = new ProcessStartInfo("explorer.exe", "\"" + hedef + "\"");
                    psi.UseShellExecute = true;
                    Process.Start(psi);
                    acilan = hedef;
                    ok = true;
                    oneAd = Path.GetFileName(hedef.TrimEnd('\\', '/'));
                    oneSinif = "CabinetWClass";
                }
                else throw new Exception("Bilinmeyen komut: " + komut);
            }
        }
        catch (Exception e) { hata = e.Message; }
        DurumYaz(n, komut, ok, hata, acilan, kokler);
        // acilan belge/klasor penceresi gorev cubugunda kalmasin: bulup one getir
        if (ok && oneAd.Length > 0) { try { OneGetirBekle(oneAd, oneSinif, oneSurec); } catch { } }
        return ok ? 0 : 1;
    }

    /* basliginda ad gecen gorunur pencere (Word: "Belge adi - Word"; Gezgin: klasor adi) */
    static IntPtr PencereBul(string ad, string sinif)
    {
        IntPtr bulunan = IntPtr.Zero;
        string a = ad.ToLowerInvariant();
        uint ben = (uint)Process.GetCurrentProcess().Id;
        EnumWindows(delegate (IntPtr h, IntPtr l)
        {
            if (!IsWindowVisible(h)) return true;
            uint pid;
            GetWindowThreadProcessId(h, out pid);
            if (pid == ben) return true;
            StringBuilder c = new StringBuilder(128);
            GetClassName(h, c, 128);
            string cs = c.ToString();
            if (sinif != null ? cs != sinif : (cs == "Chrome_WidgetWin_1" || cs == "CabinetWClass")) return true;
            StringBuilder t = new StringBuilder(1024);
            GetWindowText(h, t, 1024);
            string ts = t.ToString().ToLowerInvariant();
            if (ts.Length == 0) return true;
            if (sinif != null ? (ts == a || ts.StartsWith(a + " ") || ts.EndsWith("\\" + a)) : ts.Contains(a)) { bulunan = h; return false; }
            return true;
        }, IntPtr.Zero);
        return bulunan;
    }

    static bool OneGetir(IntPtr h)
    {
        if (IsIconic(h)) ShowWindow(h, 9); // SW_RESTORE
        if (GetForegroundWindow() == h) return true;
        SetForegroundWindow(h);
        if (GetForegroundWindow() == h) return true;
        // on plandaki pencerenin girdisine baglanip one al (Windows izin vermediyse)
        uint p;
        IntPtr on = GetForegroundWindow();
        uint onIs = on == IntPtr.Zero ? 0 : GetWindowThreadProcessId(on, out p);
        uint benIs = GetCurrentThreadId();
        bool bagli = onIs != 0 && onIs != benIs && AttachThreadInput(benIs, onIs, true);
        try { BringWindowToTop(h); SetForegroundWindow(h); }
        finally { if (bagli) AttachThreadInput(benIs, onIs, false); }
        if (GetForegroundWindow() == h) return true;
        // olmadiysa en azindan ekranda en uste cikar (odak vermeden)
        const uint KONUM_YOK = 0x0001 | 0x0002 | 0x0040; // SWP_NOSIZE | SWP_NOMOVE | SWP_SHOWWINDOW
        SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, KONUM_YOK);  // HWND_TOPMOST
        SetWindowPos(h, new IntPtr(-2), 0, 0, 0, 0, KONUM_YOK);  // HWND_NOTOPMOST
        return false;
    }

    /* pencere acilana kadar (en cok 25 sn) bekle, one getir; Word acilirken baska pencere one gecerse bir kez daha dene */
    /* surecin (Word) gorunur bir penceresi: belge acilmadan once cikan soru penceresi de olabilir */
    static IntPtr SurecPenceresi(string surec)
    {
        HashSet<uint> pidler = new HashSet<uint>();
        try { foreach (Process p in Process.GetProcessesByName(surec)) pidler.Add((uint)p.Id); } catch { }
        if (pidler.Count == 0) return IntPtr.Zero;
        IntPtr bulunan = IntPtr.Zero;
        EnumWindows(delegate (IntPtr h, IntPtr l)
        {
            if (!IsWindowVisible(h)) return true;
            uint pid;
            GetWindowThreadProcessId(h, out pid);
            if (!pidler.Contains(pid)) return true;
            StringBuilder t = new StringBuilder(256);
            GetWindowText(h, t, 256);
            if (t.Length == 0) return true;
            bulunan = h; // EnumWindows ustten alta gider: ilk bulunan en ustteki
            return false;
        }, IntPtr.Zero);
        return bulunan;
    }

    static void OneGetirBekle(string ad, string sinif, string surec)
    {
        IntPtr ilkOn = GetForegroundWindow();
        DateTime bas = DateTime.Now, son = bas.AddSeconds(25);
        IntPtr h = IntPtr.Zero;
        while (DateTime.Now < son)
        {
            h = PencereBul(ad, sinif);
            if (h != IntPtr.Zero) break;
            // belge penceresi 4 sn'de cikmadiysa Word bir soru gosteriyor olabilir: onu one getir, belge gelince ona gec
            if (surec != null && (DateTime.Now - bas).TotalSeconds > 4)
            {
                IntPtr w = SurecPenceresi(surec);
                if (w != IntPtr.Zero && (GetForegroundWindow() != w || IsIconic(w))) OneGetir(w);
            }
            Thread.Sleep(250);
        }
        if (h == IntPtr.Zero) return;
        OneGetir(h);
        // Word acilirken kendi penceresini yeniden kurabilir; kullanici baska pencereye gectiyse karisma
        for (int i = 0; i < 6; i++)
        {
            Thread.Sleep(500);
            IntPtr y = PencereBul(ad, sinif);
            if (y != IntPtr.Zero) h = y;
            IntPtr on = GetForegroundWindow();
            if (IsIconic(h) || (on != h && (on == ilkOn || on == IntPtr.Zero))) OneGetir(h);
        }
    }

    static string Al(Dictionary<string, string> q, string k)
    {
        string v;
        return q.TryGetValue(k, out v) ? v : "";
    }

    static Dictionary<string, string> Ayristir(string ham, out string komut)
    {
        Dictionary<string, string> q = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        komut = "";
        if (string.IsNullOrEmpty(ham)) return q;
        string s = ham.Trim().Trim('"');
        int c = s.IndexOf(':');
        if (c >= 0) s = s.Substring(c + 1);
        s = s.TrimStart('/');
        int qi = s.IndexOf('?');
        komut = (qi >= 0 ? s.Substring(0, qi) : s).Trim('/').ToLowerInvariant();
        if (qi >= 0)
        {
            foreach (string par in s.Substring(qi + 1).Split('&'))
            {
                if (par.Length == 0) continue;
                int e = par.IndexOf('=');
                string k = e >= 0 ? par.Substring(0, e) : par;
                string v = e >= 0 ? par.Substring(e + 1) : "";
                try { v = Uri.UnescapeDataString(v); } catch { }
                q[k] = v;
            }
        }
        return q;
    }

    static bool GuvenliKimlik(string k)
    {
        if (string.IsNullOrEmpty(k) || k.Length < 8 || k.Length > 64) return false;
        foreach (char ch in k) if (!(char.IsLetterOrDigit(ch) && ch < 128) && ch != '-') return false;
        return true;
    }

    // kayit klasorune gore yolu tam yola cevirir; klasor disina cikmaya izin vermez
    static string Birlestir(string kok, string yol)
    {
        string r = (yol ?? "").Replace('/', '\\').Trim('\\');
        foreach (string p in r.Split('\\'))
            if (p == ".." || p == "." || p.IndexOf(':') >= 0) throw new Exception("Ge\u00e7ersiz yol.");
        string k = Path.GetFullPath(kok).TrimEnd('\\');
        string tam = Path.GetFullPath(r.Length > 0 ? Path.Combine(k, r) : k);
        if (!tam.Equals(k, StringComparison.OrdinalIgnoreCase) && !tam.StartsWith(k + "\\", StringComparison.OrdinalIgnoreCase))
            throw new Exception("Kay\u0131t klas\u00f6r\u00fc d\u0131\u015f\u0131nda bir yol.");
        return tam;
    }

    /* isaret dosyasindaki kimlikler birebir karsilastirilir; Indirilenler, gecici klasorler, AppData ve surucu kokleri hic kok sayilmaz */
    static bool IsaretUyar(string dizin, string kok)
    {
        try
        {
            if (string.IsNullOrEmpty(dizin) || YasakYer(dizin)) return false;
            string f = Path.Combine(dizin, ISARET);
            if (!File.Exists(f)) return false;
            string t = File.ReadAllText(f);
            foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(t, "--uzl-kok:\\s*\"([A-Za-z0-9-]{8,64})\"|/\\* kok: ([A-Za-z0-9-]{8,64}) \\*/"))
            {
                string v = m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value;
                if (string.Equals(v, kok, StringComparison.Ordinal)) return true;
            }
            return false;
        }
        catch { return false; }
    }

    static bool AltindaMi(string yol, string ust)
    {
        if (string.IsNullOrEmpty(ust)) return false;
        ust = ust.TrimEnd('\\');
        return yol.Equals(ust, StringComparison.OrdinalIgnoreCase) || yol.StartsWith(ust + "\\", StringComparison.OrdinalIgnoreCase);
    }

    static bool YasakYer(string dizin)
    {
        try
        {
            string d = Path.GetFullPath(dizin).TrimEnd('\\');
            if (d.Length <= 3) return true; // C:\ gibi surucu koku
            string ev = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            string[] yasak = {
                Path.Combine(ev, "Downloads"), Path.Combine(ev, "OneDrive\\Downloads"), Path.GetTempPath(),
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                Environment.GetFolderPath(Environment.SpecialFolder.InternetCache),
                Environment.GetFolderPath(Environment.SpecialFolder.Windows),
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86)
            };
            foreach (string y in yasak) if (AltindaMi(d, y)) return true;
            string ad = Path.GetFileName(d).ToLowerInvariant();
            if (ad == "downloads" || ad == "indirilenler") return true;
        }
        catch { return true; }
        return false;
    }

    /* bu bilgisayarda ilk kez gorulen kayit klasoru icin kullanicinin onayi (bir kez) */
    static bool KokOnay(string yol)
    {
        using (Form f = new Form())
        {
            f.TopMost = true;
            f.ShowInTaskbar = false;
            f.StartPosition = FormStartPosition.CenterScreen;
            f.Size = new System.Drawing.Size(1, 1);
            f.Opacity = 0;
            f.Show();
            f.Activate();
            return MessageBox.Show(f, "Rida program\u0131 bu klas\u00f6rdeki belgeleri a\u00e7mak istiyor:\r\n\r\n" + yol + "\r\n\r\nBu sizin Rida kay\u0131t klas\u00f6r\u00fcn\u00fcz m\u00fc? (Bu bir kez sorulur.)", "Rida", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes;
        }
    }

    /* tarayicinin koydugu isaret programin kendi sayfasindan geldiyse (http adresi yoksa) kaldirilir; internetten inen belge korumali kalir */
    static void IsaretKaldir(string hedef)
    {
        try
        {
            string z = "";
            try
            {
                Microsoft.Win32.SafeHandles.SafeFileHandle sh = CreateFileW(hedef + ":Zone.Identifier", 0x80000000, 1, IntPtr.Zero, 3, 0, IntPtr.Zero);
                if (sh.IsInvalid) return;
                using (FileStream fs = new FileStream(sh, FileAccess.Read))
                using (StreamReader r = new StreamReader(fs)) z = r.ReadToEnd();
            }
            catch { return; }
            string k = z.ToLowerInvariant();
            if (k.Contains("http://") || k.Contains("https://") || k.Contains("ftp://")) return;
            DeleteFileW(hedef + ":Zone.Identifier");
        }
        catch { }
    }

    static string KokBul(string kok, string ipucu, string yol, Dictionary<string, string> kokler)
    {
        // 0) bu bilgisayarda daha once onaylanan
        string y;
        if (kokler.TryGetValue(kok, out y) && IsaretUyar(y, kok)) return y;
        string bulunan = KokAra(kok, ipucu);
        if (bulunan != null) return KokOnay(bulunan) ? bulunan : null;
        // kullaniciya sor: kendi sectigi klasor onay sayilir
        return Sor(kok, yol);
    }

    static string KokAra(string kok, string ipucu)
    {
        // 1) programin bildirdigi tam yol ve ust klasorleri
        if (!string.IsNullOrEmpty(ipucu))
        {
            try
            {
                string d = ipucu;
                for (int i = 0; i < 16 && !string.IsNullOrEmpty(d); i++)
                {
                    if (IsaretUyar(d, kok)) return Path.GetFullPath(d).TrimEnd('\\');
                    d = Path.GetDirectoryName(d);
                }
            }
            catch { }
        }
        // 2) bilgisayarda ara
        return Ara(kok);
    }

    static bool Atla(string ad)
    {
        switch (ad.ToLowerInvariant())
        {
            case "appdata": case "windows": case "program files": case "program files (x86)": case "programdata":
            case "node_modules": case "system volume information": case "recovery": case "perflogs": case "msocache":
            case "application data": case "local settings": case "cookies": case "nethood": case "printhood":
            case "recent": case "sendto": case "templates": case "documents and settings": case "downloads": case "indirilenler":
                return true;
        }
        return false;
    }

    static string Ara(string kok)
    {
        List<KeyValuePair<string, int>> bas = new List<KeyValuePair<string, int>>();
        string ev = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        if (!string.IsNullOrEmpty(ev)) bas.Add(new KeyValuePair<string, int>(ev, 7));
        try
        {
            foreach (DriveInfo dr in DriveInfo.GetDrives())
            {
                if (dr.DriveType != DriveType.Fixed || !dr.IsReady) continue;
                string kd = dr.RootDirectory.FullName;
                if (!string.IsNullOrEmpty(ev) && ev.StartsWith(kd, StringComparison.OrdinalIgnoreCase)) bas.Add(new KeyValuePair<string, int>(kd, 3));
                else bas.Add(new KeyValuePair<string, int>(kd, 5));
            }
        }
        catch { }
        Stopwatch sw = Stopwatch.StartNew();
        int sayac = 0;
        HashSet<string> gorulen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (KeyValuePair<string, int> b in bas)
        {
            Queue<KeyValuePair<string, int>> kuyruk = new Queue<KeyValuePair<string, int>>();
            kuyruk.Enqueue(new KeyValuePair<string, int>(b.Key, 0));
            while (kuyruk.Count > 0)
            {
                if (sw.ElapsedMilliseconds > 30000 || ++sayac > 400000) return null;
                KeyValuePair<string, int> x = kuyruk.Dequeue();
                if (!gorulen.Add(x.Key)) continue;
                if (IsaretUyar(x.Key, kok)) return x.Key.TrimEnd('\\');
                if (x.Value >= b.Value) continue;
                string[] alt;
                try { alt = Directory.GetDirectories(x.Key); } catch { continue; }
                foreach (string a in alt)
                {
                    string ad = Path.GetFileName(a);
                    if (ad.StartsWith(".") || ad.StartsWith("$") || Atla(ad)) continue;
                    try
                    {
                        FileAttributes at = File.GetAttributes(a);
                        bool gizli = (at & FileAttributes.Hidden) != 0;
                        if (gizli && ((at & FileAttributes.System) != 0 || (at & FileAttributes.ReparsePoint) != 0)) continue;
                    }
                    catch { continue; }
                    kuyruk.Enqueue(new KeyValuePair<string, int>(a, x.Value + 1));
                }
            }
        }
        return null;
    }

    static string Sor(string kok, string yol)
    {
        using (Form f = new Form())
        using (FolderBrowserDialog d = new FolderBrowserDialog())
        {
            f.TopMost = true;
            f.ShowInTaskbar = false;
            f.StartPosition = FormStartPosition.CenterScreen;
            f.Size = new System.Drawing.Size(1, 1);
            f.Opacity = 0;
            f.Show();
            f.Activate();
            d.Description = "Rida: kay\u0131t klas\u00f6r\u00fcn\u00fcz\u00fc se\u00e7in (i\u00e7inde 2026, 2027 gibi y\u0131l klas\u00f6rleri olan klas\u00f6r). Bu bir kez sorulur.";
            d.ShowNewFolderButton = false;
            for (int deneme = 0; deneme < 3; deneme++)
            {
                if (d.ShowDialog(f) != DialogResult.OK) return null;
                string s = d.SelectedPath.TrimEnd('\\');
                if (YasakYer(s)) { MessageBox.Show(f, "Bu klas\u00f6r kay\u0131t klas\u00f6r\u00fc olamaz.", "Rida", MessageBoxButtons.OK, MessageBoxIcon.Information); continue; }
                if (IsaretUyar(s, kok)) return s;
                bool icinde = false;
                if (!string.IsNullOrEmpty(yol))
                {
                    try { string h = Birlestir(s, yol); icinde = File.Exists(h) || Directory.Exists(h); } catch { }
                }
                if (icinde)
                {
                    try { File.AppendAllText(Path.Combine(s, ISARET), "\r\n/* kok: " + kok + " */\r\n", new UTF8Encoding(false)); } catch { }
                    return s;
                }
                MessageBox.Show(f, "Se\u00e7ti\u011finiz klas\u00f6r programda ba\u011fl\u0131 olan kay\u0131t klas\u00f6r\u00fc de\u011fil. Program\u0131n Ayarlar > Kay\u0131t klas\u00f6r\u00fc b\u00f6l\u00fcm\u00fcnde ad\u0131 yazan klas\u00f6r\u00fc se\u00e7in.", "Rida", MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
        }
        return null;
    }

    static Dictionary<string, string> KoklerOku()
    {
        Dictionary<string, string> d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            string f = Path.Combine(Dizin, "kokler.txt");
            if (!File.Exists(f)) return d;
            foreach (string satir in File.ReadAllLines(f, Encoding.UTF8))
            {
                int t = satir.IndexOf('\t');
                if (t > 0 && GuvenliKimlik(satir.Substring(0, t))) d[satir.Substring(0, t)] = satir.Substring(t + 1).Trim();
            }
        }
        catch { }
        return d;
    }

    static void KoklerYaz(Dictionary<string, string> d)
    {
        try
        {
            StringBuilder sb = new StringBuilder();
            foreach (KeyValuePair<string, string> kv in d) sb.Append(kv.Key).Append('\t').Append(kv.Value).Append("\r\n");
            File.WriteAllText(Path.Combine(Dizin, "kokler.txt"), sb.ToString(), new UTF8Encoding(false));
        }
        catch { }
    }

    static string J(string s)
    {
        if (s == null) s = "";
        StringBuilder b = new StringBuilder("\"");
        foreach (char c in s)
        {
            if (c == '"' || c == '\\') b.Append('\\').Append(c);
            else if (c < 0x20 || c == '<' || c == '>' || c == '\u2028' || c == '\u2029') b.Append("\\u").Append(((int)c).ToString("x4"));
            else b.Append(c);
        }
        return b.Append('"').ToString();
    }

    static void DurumYaz(string n, string komut, bool ok, string hata, string acilan, Dictionary<string, string> kokler)
    {
        StringBuilder sb = new StringBuilder();
        sb.Append("window.__uzlYardimci&&window.__uzlYardimci({\"surum\":").Append(SURUM);
        sb.Append(",\"n\":").Append(J(n)).Append(",\"komut\":").Append(J(komut));
        sb.Append(",\"ok\":").Append(ok ? "true" : "false").Append(",\"hata\":").Append(J(hata));
        sb.Append(",\"acilan\":").Append(J(acilan)).Append(",\"zaman\":").Append(J(DateTime.Now.ToString("yyyy-MM-ddTHH:mm:ss")));
        sb.Append(",\"kokler\":{");
        bool ilk = true;
        foreach (KeyValuePair<string, string> kv in kokler)
        {
            if (!ilk) sb.Append(',');
            ilk = false;
            sb.Append(J(kv.Key)).Append(':').Append(J(kv.Value));
        }
        sb.Append("}});\r\n");
        string yol = Path.Combine(Dizin, "durum.js"), gecici = yol + "." + Process.GetCurrentProcess().Id + ".tmp";
        for (int deneme = 0; deneme < 5; deneme++)
        {
            try
            {
                File.WriteAllText(gecici, sb.ToString(), new UTF8Encoding(false));
                if (File.Exists(yol)) File.Replace(gecici, yol, null); else File.Move(gecici, yol);
                return;
            }
            catch { Thread.Sleep(100); }
        }
        try { File.Delete(gecici); } catch { }
    }
}
'@
  $sha = [Security.Cryptography.SHA256]::Create()
  $imza = 'v1-' + ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($kaynak))).Replace('-', '').Substring(0, 16))
  $imzaDosya = Join-Path $yd 'imza.txt'
  $mevcut = ''
  if (Test-Path -LiteralPath $imzaDosya) { $mevcut = ([IO.File]::ReadAllText($imzaDosya)).Trim() }
  $sonuc = 'hazir'
  if (-not (Test-Path -LiteralPath $exe) -or $mevcut -ne $imza) {
    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    if (-not (Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
    if (-not (Test-Path -LiteralPath $csc)) { throw 'Bu bilgisayarda .NET Framework 4 derleyicisi (csc.exe) yok.' }
    $cs = Join-Path $yd 'UzlastirmaAc.cs'
    $yeni = Join-Path $yd 'UzlastirmaAc.yeni.exe'
    [IO.File]::WriteAllText($cs, $kaynak, (New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $yeni) { Remove-Item -LiteralPath $yeni -Force }
    $cikti = & $csc /nologo /target:winexe /optimize+ ('/out:' + $yeni) /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $cs 2>&1
    Remove-Item -LiteralPath $cs -ErrorAction SilentlyContinue
    if (-not (Test-Path -LiteralPath $yeni)) { throw ('Belge acici derlenemedi: ' + (($cikti | Out-String).Trim())) }
    # eski acici o an calisiyorsa (pencere one getirme, en cok ~30 sn) dosyasi kilitli olabilir: biraz bekle
    for ($i = 0; $i -lt 40; $i++) {
      try { Move-Item -LiteralPath $yeni -Destination $exe -Force -ErrorAction Stop; break }
      catch { if ($i -eq 39) { throw ('Belge acici guncellenemedi: ' + $_.Exception.Message) }; Start-Sleep -Milliseconds 750 }
    }
    [IO.File]::WriteAllText($imzaDosya, $imza)
    $sonuc = 'kuruldu'
  }
  $k = 'HKCU:\Software\Classes\uzlastirma-ofisi'
  $komut = '"' + $exe + '" "%1"'
  $simdiki = (Get-ItemProperty -LiteralPath ($k + '\shell\open\command') -ErrorAction SilentlyContinue).'(default)'
  if ($simdiki -ne $komut) {
    if (-not (Test-Path -LiteralPath ($k + '\shell\open\command'))) { New-Item -Path ($k + '\shell\open\command') -Force | Out-Null }
    Set-ItemProperty -LiteralPath $k -Name '(default)' -Value 'URL:Rida'
    New-ItemProperty -LiteralPath $k -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
    Set-ItemProperty -LiteralPath ($k + '\shell\open\command') -Name '(default)' -Value $komut
    if ($sonuc -eq 'hazir') { $sonuc = 'kuruldu' }
  }
  # tarayicinin "... acilsin mi?" sorusundaki ad
  $fa = (Get-ItemProperty -LiteralPath ($k + '\shell\open') -ErrorAction SilentlyContinue).FriendlyAppName
  if ($fa -ne 'Rida') {
    Set-ItemProperty -LiteralPath ($k + '\shell\open') -Name 'FriendlyAppName' -Value 'Rida'
    Set-ItemProperty -LiteralPath $k -Name '(default)' -Value 'URL:Rida'
  }
  if ($sonuc -ne 'hazir' -or -not (Test-Path -LiteralPath (Join-Path $yd 'durum.js'))) {
    Start-Process -FilePath $exe -Wait
  }
  return $sonuc
}
try { Yardimci-Kur | Out-Null } catch {}

# Programi ac (Chrome, yoksa Edge)
$adaylar = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
$tarayici = $adaylar | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$url = ([uri]$html).AbsoluteUri
if ($tarayici) { Start-Process -FilePath $tarayici -ArgumentList @("--app=`"$url`"", '--start-maximized') }
else { Start-Process $html }
if ($Kur) { Mesaj "Kurulum tamamlandi. Masaustundeki 'Rida' simgesiyle acabilirsiniz. Yeni surumler programi her acisinizda kendiliginden gelir." $AD }
