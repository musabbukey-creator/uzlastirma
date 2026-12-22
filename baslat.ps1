# Uzlastirma Ofisi baslatici: guncellemeyi kontrol eder, programi acar.
param([switch]$Kur)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$BASE = 'https://musabbukey-creator.github.io/uzlastirma/'
$dir = Join-Path $env:LOCALAPPDATA 'UzlastirmaOfisi'
$html = Join-Path $dir 'index.html'
$surumDosya = Join-Path $dir 'surum.txt'
New-Item -ItemType Directory -Force $dir | Out-Null
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

function Mesaj($metin, $baslik) {
  try { Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show($metin, $baslik) } catch { Write-Host $metin }
}
function Indir($rel, $hedef, $iz) {
  $tmp = "$hedef.yeni"
  Invoke-WebRequest -UseBasicParsing -Uri ($BASE + $rel + '?v=' + $iz) -OutFile $tmp -TimeoutSec 300
  Move-Item -Force $tmp $hedef
}

# Guncelleme
try {
  $j = Invoke-RestMethod -UseBasicParsing -Uri ($BASE + 'surum.json?t=' + [DateTime]::UtcNow.Ticks) -TimeoutSec $(if ($Kur) { 30 } else { 6 })
  $yerel = ''
  if (Test-Path $surumDosya) { $yerel = (Get-Content $surumDosya -Raw).Trim() }
  if ($j.surum -and (($j.surum -ne $yerel) -or -not (Test-Path $html))) {
    if ($Kur) { Write-Host "Program indiriliyor (yaklasik 9 MB)..." }
    Indir 'index.html' $html $j.surum
    if ((Get-Item $html).Length -lt 1000000) { throw 'Program dosyasi eksik indi.' }
    Indir 'uzlastirma.ico' (Join-Path $dir 'uzlastirma.ico') $j.surum
    Indir 'baslat.ps1' (Join-Path $dir 'baslat.ps1') $j.surum
    Set-Content -Path $surumDosya -Value $j.surum -Encoding ASCII
  }
} catch {
  if (-not (Test-Path $html)) {
    Mesaj ("Program indirilemedi. Internet baglantinizi kontrol edip tekrar deneyin.`n`n" + $_.Exception.Message) 'Uzlastirma Ofisi'
    exit 1
  }
}

# Kurulum: masaustu ve Baslat menusu simgesi
if ($Kur) {
  $ad = 'Uzla' + [char]0x15F + 't' + [char]0x131 + 'rma Ofisi'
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
      $lnk.IconLocation = (Join-Path $dir 'uzlastirma.ico') + ',0'
      $lnk.Description = $ad
      $lnk.WindowStyle = 7
      $lnk.Save()
    } catch {}
  }
  }
}

# Programi ac (Chrome, yoksa Edge)
$adaylar = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
$tarayici = $adaylar | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$url = ([uri]$html).AbsoluteUri
if ($tarayici) { Start-Process -FilePath $tarayici -ArgumentList @("--app=`"$url`"", '--start-maximized') }
else { Start-Process $html }
if ($Kur) { Mesaj "Kurulum tamamlandi. Masaustundeki 'Uzlastirma Ofisi' simgesiyle acabilirsiniz. Yeni surumler programi her acisinizda kendiliginden gelir." 'Uzlastirma Ofisi' }
