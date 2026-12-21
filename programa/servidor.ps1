# Imóveis 3D - servidor local (não precisa instalar nada, usa o que já vem no Windows)
# Serve a pasta "site" em http://localhost:8765 e abre numa janela própria do Chrome, em tela cheia. Sem internet.
$ErrorActionPreference = 'Stop'
$porta  = 8765
$url    = "http://localhost:$porta/"
$raiz   = (Resolve-Path (Join-Path $PSScriptRoot '..\site')).Path
$perfil = Join-Path $env:LOCALAPPDATA 'Imoveis3D\perfil'   # perfil separado: não mistura com o Chrome dela e guarda o que o site salva

# atalho "Imóveis 3D" na área de trabalho, com o ícone: criado uma vez só (se apagar, não volta)
$marca = Join-Path $env:LOCALAPPDATA 'Imoveis3D\atalho-th.txt'
if (-not (Test-Path $marca)) { try {
    $base = Split-Path $PSScriptRoot -Parent
    $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Imóveis 3D.lnk'))
    $lnk.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'
    $lnk.Arguments = '"' + (Join-Path $base 'Abrir Imoveis 3D.vbs') + '"'
    $lnk.WorkingDirectory = $base; $lnk.IconLocation = (Join-Path $PSScriptRoot 'icone-th.ico') + ',0'; $lnk.Description = 'Abrir o Imóveis 3D'
    $lnk.Save()
    New-Item -ItemType File -Force $marca | Out-Null
} catch {} }

# telinha "Abrindo…" enquanto o navegador sobe
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$tela = New-Object System.Windows.Forms.Form
$tela.FormBorderStyle = 'None'; $tela.StartPosition = 'CenterScreen'; $tela.Size = New-Object System.Drawing.Size(420, 170)
$tela.BackColor = [System.Drawing.Color]::FromArgb(14, 106, 64); $tela.TopMost = $true; $tela.ShowInTaskbar = $false
$t1 = New-Object System.Windows.Forms.Label
$t1.Text = 'Imóveis 3D'; $t1.ForeColor = 'White'; $t1.Font = New-Object System.Drawing.Font('Segoe UI', 20, [System.Drawing.FontStyle]::Bold)
$t1.AutoSize = $false; $t1.TextAlign = 'MiddleCenter'; $t1.SetBounds(0, 35, 420, 50)
$t2 = New-Object System.Windows.Forms.Label
$t2.Text = 'Abrindo…'; $t2.ForeColor = [System.Drawing.Color]::FromArgb(205, 235, 215); $t2.Font = New-Object System.Drawing.Font('Segoe UI', 12)
$t2.AutoSize = $false; $t2.TextAlign = 'MiddleCenter'; $t2.SetBounds(0, 95, 420, 30)
$tela.Controls.AddRange(@($t1, $t2)); $tela.Show(); [System.Windows.Forms.Application]::DoEvents()

function Abrir-Janela {
    $cands = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
    $nav = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    # modo quiosque = tela cheia de verdade (o --start-fullscreen não funciona em janela de app). Para fechar: Alt+F4 ou o botão que desce do topo
    if ($nav -like '*chrome.exe') {
        Start-Process $nav -ArgumentList @("--app=$url", '--kiosk', "--user-data-dir=`"$perfil`"", '--no-first-run', '--no-default-browser-check')
    } elseif ($nav) {
        Start-Process $nav -ArgumentList @('--kiosk', $url, '--edge-kiosk-type=fullscreen', "--user-data-dir=`"$perfil`"", '--no-first-run', '--no-default-browser-check')
    } else { Start-Process $url }   # sem Chrome nem Edge: navegador padrão
    # deixa a telinha uns segundos, até a janela aparecer
    $fim = (Get-Date).AddSeconds(3)
    while ((Get-Date) -lt $fim) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
    $tela.Close()
}

# já está rodando? se for este mesmo Imóveis 3D, só abre a janela.
# se for um servidor velho (de uma pasta apagada ou de outra versão), desliga ele e sobe este
$ocupada = $false
try { $t = New-Object System.Net.Sockets.TcpClient; $t.Connect('127.0.0.1', $porta); $t.Close(); $ocupada = $true } catch {}
if ($ocupada) {
    $minha = (Get-Content (Join-Path $raiz 'versao.txt') -Raw).Trim()
    $dele = ''; try { $dele = (New-Object System.Net.WebClient).DownloadString("$url" + "versao.txt").Trim() } catch {}
    if ($dele -eq $minha) { Abrir-Janela; exit }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*servidor.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 800
}

$tipos = @{
    '.html'='text/html; charset=utf-8'; '.htm'='text/html; charset=utf-8'; '.js'='application/javascript; charset=utf-8'
    '.css'='text/css; charset=utf-8'; '.json'='application/json; charset=utf-8'; '.geojson'='application/json; charset=utf-8'
    '.txt'='text/plain; charset=utf-8'; '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.webp'='image/webp'
    '.svg'='image/svg+xml'; '.gif'='image/gif'; '.ico'='image/x-icon'; '.woff2'='font/woff2'; '.woff'='font/woff'
    '.glb'='model/gltf-binary'; '.mp4'='video/mp4'; '.pdf'='application/pdf'
}

$l = New-Object System.Net.HttpListener
$l.Prefixes.Add($url)
$l.Start()
Abrir-Janela

# a janela do Imóveis 3D ainda está aberta? (o Chrome/Edge dela usa o perfil próprio)
function Janela-Aberta { [bool](Get-CimInstance Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe'" | Where-Object { $_.CommandLine -like "*Imoveis3D\perfil*" } | Select-Object -First 1) }
$viu = $false; $faltas = 0; $prox = (Get-Date).AddSeconds(2)

while ($l.IsListening) {
    # espera um pedido sem travar, para poder ver se a janela foi fechada (X, Alt+F4 ou o botão Fechar)
    $ar = $l.BeginGetContext($null, $null)
    while (-not $ar.AsyncWaitHandle.WaitOne(500)) {
        if ((Get-Date) -lt $prox) { continue }
        $prox = (Get-Date).AddSeconds(2)
        if (Janela-Aberta) { $viu = $true; $faltas = 0 }
        elseif ($viu) { $faltas++; if ($faltas -ge 2) { $l.Stop(); exit } }   # fechou: desliga o servidor e não sobra nada aberto
    }
    $c = $l.EndGetContext($ar)
    $res = $c.Response
    try {
        # botão "Fechar" do site (aparece ao passar o mouse no topo): fecha a janela do Imóveis 3D e desliga o servidor
        if ($c.Request.Url.AbsolutePath -eq '/__fechar') {
            $res.StatusCode = 204; $res.Close()
            Get-CimInstance Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe'" |
                Where-Object { $_.CommandLine -like "*Imoveis3D\perfil*" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
            $l.Stop(); break
        }
        $rel = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath).TrimStart('/') -replace '/', '\'
        $arq = [IO.Path]::GetFullPath((Join-Path $raiz $rel))
        if (-not $arq.StartsWith($raiz, [StringComparison]::OrdinalIgnoreCase)) { $res.StatusCode = 403; $res.Close(); continue }
        if (Test-Path $arq -PathType Container) {
            if (-not $c.Request.Url.AbsolutePath.EndsWith('/')) { $res.Redirect($c.Request.Url.AbsolutePath + '/'); $res.Close(); continue }
            $arq = Join-Path $arq 'index.html'
        }
        if (Test-Path $arq -PathType Leaf) {
            $ext = [IO.Path]::GetExtension($arq).ToLower()
            $res.ContentType = if ($tipos.ContainsKey($ext)) { $tipos[$ext] } else { 'application/octet-stream' }
            $res.Headers.Add('Cache-Control', 'no-cache')
            $b = [IO.File]::ReadAllBytes($arq)
            $res.ContentLength64 = $b.Length
            $res.OutputStream.Write($b, 0, $b.Length)
        } else { $res.StatusCode = 404 }
    } catch { try { $res.StatusCode = 500 } catch {} }
    finally { try { $res.Close() } catch {} }
}
