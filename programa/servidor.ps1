# Imóveis 3D - servidor local (não precisa instalar nada, usa o que já vem no Windows)
# Serve a pasta "site" em http://localhost:8765 e abre o projeto numa janela própria do Chrome, em tela cheia. Sem internet.
# A tela de disponibilidade abre no Chrome normal; o que ela grava fica num arquivo que os dois Chromes leem por aqui
# Com -Novidades (chamado pelo Atualizar projeto): não abre o projeto, mostra a tela "O que tem de novo" numa janela própria
param([switch]$Novidades)
$ErrorActionPreference = 'Stop'
$porta  = 8765
$url    = "http://localhost:$porta/"
$raiz   = (Resolve-Path (Join-Path $PSScriptRoot '..\site')).Path
$perfil = Join-Path $env:LOCALAPPDATA 'Imoveis3D\perfil'   # perfil separado: não mistura com o Chrome dela e guarda o que o site salva
$perfilNov = Join-Path $env:LOCALAPPDATA 'Imoveis3D\novidades'   # outro só da janela de novidades: com o mesmo perfil, o 3D aberto por ela não ficaria em tela cheia
$disp   = Join-Path $env:LOCALAPPDATA 'Imoveis3D\disponibilidade-v1.json'   # NOME FIXO: não muda entre versões

# atalho "Abrir projeto" na própria pasta do projeto, com o ícone: confere a cada abertura.
# não existe -> cria; existe mas aponta para outra pasta (mudou de lugar) -> corrige
$base = Split-Path $PSScriptRoot -Parent; $mesa = [Environment]::GetFolderPath('Desktop')
try {
    $sh = New-Object -ComObject WScript.Shell; $lnkP = Join-Path $base 'Abrir projeto.lnk'; $novo = -not (Test-Path $lnkP); $alvo = '"' + (Join-Path $PSScriptRoot 'abrir.vbs') + '"'
    $lnk = $sh.CreateShortcut($lnkP)
    if (-not (Test-Path $lnkP) -or $lnk.Arguments -ne $alvo -or $lnk.IconLocation -notlike '*icone-th.ico*') {
        $lnk.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'; $lnk.Arguments = $alvo
        $lnk.WorkingDirectory = $base; $lnk.IconLocation = (Join-Path $PSScriptRoot 'icone-th.ico') + ',0'; $lnk.Description = 'Abrir o Imóveis 3D'
        $lnk.Save()
    }
    # os antigos saem só depois de o novo existir (na área de trabalho não fica nenhum)
    if (Test-Path $lnkP) {
        $velhos = @(@('Imóveis 3D.lnk', '*Abrir Imoveis 3D.vbs*'), @('Atualizar projeto.lnk', '*programa\atualizar.vbs*'))
        # só na primeira vez: se depois alguém puser um atalho na área de trabalho por conta própria, ele fica
        if ($novo -and $base -ne $mesa) { $velhos += , @('Abrir projeto.lnk', '*programa\abrir.vbs*') }
        foreach ($v in $velhos) {
            $velho = Join-Path $mesa $v[0]; if ((Test-Path $velho) -and $sh.CreateShortcut($velho).Arguments -like $v[1]) { Remove-Item $velho }
        }
        foreach ($v in 'Abrir Imoveis 3D.vbs', 'Atualizar Imoveis 3D.vbs', 'Abrir projeto.bat') { $v = Join-Path $base $v; if (Test-Path $v) { Remove-Item $v } }
    }
} catch {}

# abertura animada: ícone do TH, nome e um prédio 3D girando enquanto é construído (uns 4 segundos)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
try { Add-Type 'using System;using System.Runtime.InteropServices;public static class DwmA{[DllImport("dwmapi.dll")]public static extern int DwmSetWindowAttribute(IntPtr h,int a,ref int v,int s);}' } catch {}
$tela = $null
if (-not $Novidades) { try {
$SW = 400; $SH = 360
$tela = New-Object System.Windows.Forms.Form
$tela.FormBorderStyle = 'None'; $tela.StartPosition = 'CenterScreen'; $tela.ClientSize = New-Object System.Drawing.Size($SW, $SH)
$tela.BackColor = [System.Drawing.Color]::FromArgb(24, 24, 28); $tela.TopMost = $true; $tela.ShowInTaskbar = $false; $tela.Opacity = 0
[System.Windows.Forms.Control].GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic,Instance').SetValue($tela, $true, $null)
$ico = $null; try { $ico = [System.Drawing.Image]::FromFile((Join-Path $PSScriptRoot 'icone-th.png')) } catch {}   # PNG: o .ico de 256 vinha como chuvisco
$fNome = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Bold)
$fFrase = New-Object System.Drawing.Font('Segoe UI', 9.5); $fPronto = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$FRASES = @('Carregando os condomínios…', 'Preparando o mapa…', 'Montando as torres…', 'Quase pronto…')
function Ez($x) { if ($x -le 0) { 0 } elseif ($x -ge 1) { 1 } else { 3 * $x * $x - 2 * $x * $x * $x } }
function Cor($a, $r, $g, $b) { [System.Drawing.Color]::FromArgb([int][Math]::Max(0.0, [Math]::Min(255, $a)), [int][Math]::Min(255, $r), [int][Math]::Min(255, $g), [int][Math]::Min(255, $b)) }
function Pincel($a, $r, $g, $b) { New-Object System.Drawing.SolidBrush((Cor $a $r $g $b)) }
function Redondo($x, $y, $w, $h, $r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = 2 * $r
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure(); return ,$p
}
function Pt($x, $y) { [System.Drawing.PointF]::new([single]$x, [single]$y) }
$script:ini = Get-Date
$tela.Add_Paint({ try {
    $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
    $t = ((Get-Date) - $script:ini).TotalSeconds; $cx = $SW / 2
    $fundo = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(0, 0, $SW, $SH)), (Cor 255 38 38 42), (Cor 255 18 18 22), 90)
    $g.FillRectangle($fundo, 0, 0, $SW, $SH)
    $g.DrawPath((New-Object System.Drawing.Pen((Cor 90 214 170 90), 1)), (Redondo 0.5 0.5 ($SW - 1) ($SH - 1) 22))
    # ícone crescendo, com brilho dourado em volta e um reflexo que passa uma vez
    $e = Ez ($t / 0.6); $is = 96 + 10 * $e; $ix = $cx - $is / 2; $iy = 90 - $is / 2
    for ($k = 4; $k -ge 1; $k--) { $g.FillPath((Pincel (22 * $e) 214 170 90), (Redondo ($ix - 3 * $k) ($iy - 3 * $k) ($is + 6 * $k) ($is + 6 * $k) (22 + 3 * $k))) }
    if ($ico -and $e -gt 0) {
        $caixa = Redondo $ix $iy $is $is 22; $g.SetClip($caixa)
        $cm = New-Object System.Drawing.Imaging.ColorMatrix; $cm.Matrix33 = [single]$e; $ia = New-Object System.Drawing.Imaging.ImageAttributes; $ia.SetColorMatrix($cm)
        $g.DrawImage($ico, (New-Object System.Drawing.Rectangle([int]$ix, [int]$iy, [int]$is, [int]$is)), [int]0, [int]0, [int]$ico.Width, [int]$ico.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
        $sp = ($t - 0.5) / 0.7
        if ($sp -gt 0 -and $sp -lt 1) { $x = $ix - $is * 0.5 + $sp * $is * 2
            $g.FillPolygon((Pincel 70 255 255 255), [System.Drawing.PointF[]]@((Pt $x $iy), (Pt ($x + $is / 5) $iy), (Pt ($x + $is / 5 - $is / 2) ($iy + $is)), (Pt ($x - $is / 2) ($iy + $is)))) }
        $g.ResetClip()
    }
    # nome
    $te = Ez (($t - 0.4) / 0.5); $w = $g.MeasureString('Imóveis 3D', $fNome).Width
    $g.DrawString('Imóveis 3D', $fNome, (Pincel (255 * $te) 255 255 255), ($cx - $w / 2), (156 + 10 * (1 - $te)))
    # prédio 3D girando enquanto sobe andar por andar
    $pe = Ez (($t - 0.8) / 2.2); $ge = Ez (($t - 0.7) / 0.3); $by = 300; $sc = 46; $fh = 0.27; $HW = 0.55; $HD = 0.42; $mHW = -0.55; $mHD = -0.42; $FL = 6
    $th = 0.6 + $t * 1.35; $c = [Math]::Cos($th); $s = [Math]::Sin($th)
    $P = { param($x, $y, $z) Pt ($cx + ($x * $c - $z * $s) * $sc) ($by - $y * $sc + ($x * $s + $z * $c) * $sc * 0.38) }
    $Luz = { param($nx, $nz, $r, $gg, $b, $extra) $xr = $nx * $c - $nz * $s; $zr = $nx * $s + $nz * $c; $k = 0.5 + 0.5 * [Math]::Max(0.0, -0.55 * $xr + 0.83 * $zr) + $extra; Pincel 255 ($r * $k) ($gg * $k) ($b * $k) }
    $g.FillEllipse((Pincel (30 * $ge) 214 170 90), ($cx - 66), ($by - 13), 132, 26); $g.FillEllipse((Pincel (35 * $ge) 214 170 90), ($cx - 44), ($by - 8), 88, 16)
    $n = $pe * $FL; $Hc = $n * $fh
    if ($Hc -gt 0.002) {
        $faces = @()
        foreach ($f in @(@(0, 1, -$HW, $HD, $HW, $HD, 4), @(1, 0, $HW, $HD, $HW, -$HD, 3), @(0, -1, $HW, -$HD, -$HW, -$HD, 4), @(-1, 0, -$HW, -$HD, -$HW, $HD, 3))) {
            $zr = $f[0] * $s + $f[1] * $c; if ($zr -gt 0) { $faces += , (@($zr) + $f) } }
        foreach ($f in $faces) {   # lados visíveis de uma caixa não se cobrem: não precisa ordenar
            $nx = $f[1]; $nz = $f[2]; $ax = $f[3]; $az = $f[4]; $bx = $f[5]; $bz = $f[6]; $nw = $f[7]
            $g.FillPolygon((& $Luz $nx $nz 236 186 100 0), [System.Drawing.PointF[]]@((& $P $ax 0 $az), (& $P $bx 0 $bz), (& $P $bx $Hc $bz), (& $P $ax $Hc $az)))
            $jan = & $Luz $nx $nz 255 232 160 0.15
            for ($k = 0; $k -lt $FL; $k++) {
                $fa = $n - $k; if ($fa -le 0.5) { break }
                $al = 255 * [Math]::Min(1.0, ($fa - 0.5) * 2); $jc = $jan.Color; $jb = Pincel $al $jc.R $jc.G $jc.B
                $y0 = $k * $fh + 0.07; $y1 = ($k + 1) * $fh - 0.07
                for ($q = 0; $q -lt $nw; $q++) { $u0 = ($q + 0.28) / $nw; $u1 = ($q + 0.72) / $nw
                    $x0 = $ax + ($bx - $ax) * $u0; $z0 = $az + ($bz - $az) * $u0; $x1 = $ax + ($bx - $ax) * $u1; $z1 = $az + ($bz - $az) * $u1
                    $g.FillPolygon($jb, [System.Drawing.PointF[]]@((& $P $x0 $y0 $z0), (& $P $x1 $y0 $z1), (& $P $x1 $y1 $z1), (& $P $x0 $y1 $z0))) }
            }
        }
        $g.FillPolygon((Pincel 255 246 214 150), [System.Drawing.PointF[]]@((& $P $mHW $Hc $HD), (& $P $HW $Hc $HD), (& $P $HW $Hc $mHD), (& $P $mHW $Hc $mHD)))
    }
    $re = Ez (($t - 2.9) / 0.5)
    if ($re -gt 0) {   # telhado de quatro águas subindo
        $T = $FL * $fh; $ap = & $P 0 ($T + 0.42 * $re) 0; $cs = @(@(-$HW, $HD), @($HW, $HD), @($HW, -$HD), @(-$HW, -$HD)); $tri = @()
        for ($k = 0; $k -lt 4; $k++) { $a = $cs[$k]; $b = $cs[($k + 1) % 4]; $mx = ($a[0] + $b[0]) / 2; $mz = ($a[1] + $b[1]) / 2
            $nx = [Math]::Sign([Math]::Round($mx, 3)); $nz = [Math]::Sign([Math]::Round($mz, 3)); $tri += , @(($nx * $s + $nz * $c), $nx, $nz, $a, $b) }
        $ks = [double[]]@($tri[0][0], $tri[1][0], $tri[2][0], $tri[3][0]); $ord = [int[]]@(0, 1, 2, 3); [Array]::Sort($ks, $ord)   # de trás para a frente
        foreach ($i in $ord) { $r = $tri[$i]
            $g.FillPolygon((& $Luz $r[1] $r[2] 200 140 70 0.05), [System.Drawing.PointF[]]@((& $P $r[3][0] $T $r[3][1]), (& $P $r[4][0] $T $r[4][1]), $ap)) }
    }
    # frases embaixo
    if ($t -lt 3.4) { if ($t -lt 0.8) { $txt = ''; $a = 0 } else { $k = [Math]::Min(3, [Math]::Floor(($t - 0.8) / 0.65)); $lt = (($t - 0.8) - $k * 0.65) / 0.65
        $txt = $FRASES[$k]; $a = if ($k -lt 3) { [Math]::Min(1.0, [Math]::Min($lt / 0.2, (1 - $lt) / 0.2)) } else { [Math]::Min(1.0, $lt / 0.2) } }
        $fo = $fFrase; $cc = @(200, 200, 205) } else { $txt = 'Pronto!'; $a = Ez (($t - 3.4) / 0.2); $fo = $fPronto; $cc = @(240, 205, 130) }
    if ($txt) { $w = $g.MeasureString($txt, $fo).Width; $g.DrawString($txt, $fo, (Pincel (255 * [Math]::Max(0.0, $a)) $cc[0] $cc[1] $cc[2]), ($cx - $w / 2), 316) }
} catch {} })
$tela.Show()
# cantos redondos e lisos no Windows 11; no 10 recorta
$liso = $false; try { $v = 2; $liso = ([DwmA]::DwmSetWindowAttribute($tela.Handle, 33, [ref]$v, 4) -eq 0) } catch {}
if (-not $liso) { $tela.Region = New-Object System.Drawing.Region((Redondo 0 0 $SW $SH 22)) }
} catch { try { if ($tela) { $tela.Close() } } catch {}; $tela = $null } }
function Animar($ate) {   # roda a animação até o segundo $ate (aparece e some com fade)
    if (-not $tela) { return }
    try {
    while ($true) { $t = ((Get-Date) - $script:ini).TotalSeconds; if ($t -ge $ate) { break }
        $tela.Opacity = [Math]::Min([Math]::Min(1.0, $t / 0.35), [Math]::Max(0.0, (4.2 - $t) / 0.4)); $tela.Invalidate(); [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 25 }
    } catch { try { $tela.Close() } catch {}; $script:tela = $null }
}
Animar 0.3

$cands = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
$nav = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
function Abrir-Projeto {
    # modo quiosque = tela cheia de verdade (o --start-fullscreen não funciona em janela de app). Para fechar: Alt+F4 ou o botão que desce do topo
    if ($nav -like '*chrome.exe') {
        Start-Process $nav -ArgumentList @("--app=$url", '--kiosk', "--user-data-dir=`"$perfil`"", '--no-first-run', '--no-default-browser-check')
    } elseif ($nav) {
        Start-Process $nav -ArgumentList @('--kiosk', $url, '--edge-kiosk-type=fullscreen', "--user-data-dir=`"$perfil`"", '--no-first-run', '--no-default-browser-check')
    } else { Start-Process $url }   # sem Chrome nem Edge: navegador padrão
}
function Abrir-Novidades {   # janela própria: sem abas nem barra de endereço, 1100x720, no centro da tela
    $u = $url + 'novidades/'; $a = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $x = [int]($a.X + [Math]::Max(0, ($a.Width - 1100) / 2)); $y = [int]($a.Y + [Math]::Max(0, ($a.Height - 720) / 2))
    if ($nav) { Start-Process $nav -ArgumentList @("--app=$u", '--window-size=1100,720', "--window-position=$x,$y", "--user-data-dir=`"$perfilNov`"", '--no-first-run', '--no-default-browser-check') }
    else { Start-Process $u }
    # guarda que as novidades desta versão já foram mostradas
    try { New-Item -ItemType Directory -Force (Join-Path $env:LOCALAPPDATA 'Imoveis3D') | Out-Null; [IO.File]::WriteAllText((Join-Path $env:LOCALAPPDATA 'Imoveis3D\novidades-mostradas.txt'), (Get-Content (Join-Path $raiz 'novidades\novidades.json') -Raw -Encoding UTF8 | ConvertFrom-Json).versao) } catch {}
}
function Abrir-Janela {
    if ($Novidades) { Abrir-Novidades; return }
    Abrir-Projeto
    # a abertura termina (o navegador abre por trás dela)
    Animar 4.2
    if ($tela) { try { $tela.Close() } catch {} }
}
# processos da janela em tela cheia ("perfil") ou da janela de novidades ("novidades"): cada uma usa o perfil próprio
function Janela($qual) { Get-CimInstance Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe'" | Where-Object { $_.CommandLine -like "*Imoveis3D\$qual*" } }

# já está rodando? se for este mesmo Imóveis 3D, só abre a janela.
# se for um servidor velho (de uma pasta apagada ou de outra versão), desliga ele e sobe este
$ocupada = $false
try { $t = New-Object System.Net.Sockets.TcpClient; $t.Connect('127.0.0.1', $porta); $t.Close(); $ocupada = $true } catch {}
if ($ocupada) {
    $minha = (Get-Content (Join-Path $raiz 'versao.txt') -Raw).Trim()
    $dele = ''; try { $dele = (New-Object System.Net.WebClient).DownloadString("$url" + "versao.txt").Trim() } catch {}
    # depois de atualizar, sempre troca: o que está ligado ainda é o programa antigo
    if ($dele -eq $minha -and -not $Novidades) { Abrir-Janela; exit }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*servidor.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 800
}

$tipos = @{
    '.html'='text/html; charset=utf-8'; '.htm'='text/html; charset=utf-8'; '.js'='application/javascript; charset=utf-8'
    '.css'='text/css; charset=utf-8'; '.json'='application/json; charset=utf-8'; '.geojson'='application/json; charset=utf-8'
    '.txt'='text/plain; charset=utf-8'; '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.webp'='image/webp'
    '.svg'='image/svg+xml'; '.gif'='image/gif'; '.ico'='image/x-icon'; '.woff2'='font/woff2'; '.woff'='font/woff'
    '.glb'='model/gltf-binary'; '.mp4'='video/mp4'; '.webm'='video/webm'; '.pdf'='application/pdf'
}

$l = New-Object System.Net.HttpListener
$l.Prefixes.Add($url)
$l.Start()
Abrir-Janela

# as páginas abertas avisam a cada 20 s (/__vivo) e quando saem (/__saiu). Sem nenhum aviso, o programa se desliga:
# 10 s depois de o 3D sair (90 s se a tela de disponibilidade ainda estiver aberta), ou 10 min se o aviso de saída não chegar.
# Conta voltas de meio segundo, não relógio: notebook dormindo não conta
$voltas = 0; $limite = 1200; $telaDisp = [DateTime]::MinValue
while ($l.IsListening) {
    $ar = $l.BeginGetContext($null, $null)
    while (-not $ar.AsyncWaitHandle.WaitOne(500)) { if (++$voltas -ge $limite) { $l.Stop(); exit } }
    $c = $l.EndGetContext($ar)
    $res = $c.Response
    try {
        $rota = $c.Request.Url.AbsolutePath; $voltas = 0; $limite = 1200
        if ($rota -like '/__*') {
            $post = $c.Request.HttpMethod -eq 'POST'
            # quem muda alguma coisa tem que ser uma página daqui (outro site aberto no Chrome não pode)
            if ($post -and $c.Request.Headers['Origin'] -ne $url.TrimEnd('/')) { $res.StatusCode = 403; continue }
            $res.StatusCode = 204; $res.Headers.Add('Cache-Control', 'no-store')
            if ($rota -eq '/__vivo') { if ($c.Request.Url.Query -eq '?d') { $telaDisp = (Get-Date).AddSeconds(90) } }
            elseif ($rota -eq '/__saiu' -and $post) {
                if ($c.Request.Url.Query -eq '?d') { $telaDisp = [DateTime]::MinValue; $limite = 180 }
                elseif ((Get-Date) -lt $telaDisp) { $limite = 180 } else { $limite = 20 }
            }
            elseif ($rota -eq '/__disp' -and $post) {
                if ($c.Request.ContentLength64 -le 0 -or $c.Request.ContentLength64 -gt 2MB) { $res.StatusCode = 400; continue }
                $rd = New-Object IO.StreamReader($c.Request.InputStream, [Text.Encoding]::UTF8); $tx = $rd.ReadToEnd()
                try { $ok = $null -ne (ConvertFrom-Json $tx).dados } catch { $ok = $false }
                if (-not $ok) { $res.StatusCode = 400; continue }
                New-Item -ItemType Directory -Force (Split-Path $disp) | Out-Null
                # grava ao lado e só depois troca: se faltar luz no meio, o anterior continua inteiro (e fica uma cópia .anterior)
                [IO.File]::WriteAllText("$disp.novo", $tx); if (Test-Path $disp) { Copy-Item $disp "$disp.anterior" -Force }; Move-Item "$disp.novo" $disp -Force
            }
            elseif ($rota -eq '/__disp') {
                if (Test-Path $disp) { $b = [IO.File]::ReadAllBytes($disp); $res.StatusCode = 200; $res.ContentType = 'application/json; charset=utf-8'; $res.ContentLength64 = $b.Length; $res.OutputStream.Write($b, 0, $b.Length) }
            }
            elseif ($rota -eq '/__editar' -and $post) { if ($nav) { Start-Process $nav -ArgumentList ($url + 'disponibilidade.html') } else { Start-Process ($url + 'disponibilidade.html') } }
            elseif ($rota -eq '/__abrir' -and $post) {
                # já está aberto? traz para a frente em vez de abrir outro
                $j = Janela 'perfil' | Where-Object { $_.CommandLine -notlike '*--type=*' } | Select-Object -First 1
                if (-not $j -or -not (New-Object -ComObject WScript.Shell).AppActivate([int]$j.ProcessId)) { Abrir-Projeto }
                $telaDisp = (Get-Date).AddSeconds(90)   # o Chrome pode demorar a abrir: não desliga antes disso
            }
            elseif ($rota -eq '/__fechar' -and $post) {   # botão Fechar do topo: fecha a tela cheia; só segue ligado se a disponibilidade estiver aberta
                $res.Close(); Janela 'perfil' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
                if ((Get-Date) -ge $telaDisp) { $l.Stop(); break }
                $limite = 180
            }
            elseif ($rota -eq '/__fecharnov' -and $post) {   # fecha só a janela de novidades
                $res.Close(); Janela 'novidades' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; $limite = 180
            }
            else { $res.StatusCode = 404 }
            continue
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
