# Imóveis 3D - atualizar pelo GitHub, com janela e barra de progresso
# Compara a versão daqui com a do GitHub; se tiver nova, baixa o pacote.zip, guarda a atual em "site_anterior" e troca.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo  = 'mateusrego155-debug/imoveis-3d'
$raw   = "https://raw.githubusercontent.com/$repo/main"
$base  = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$site  = Join-Path $base 'site'
try { Add-Type 'using System;using System.Runtime.InteropServices;public static class Dwm{[DllImport("dwmapi.dll")]public static extern int DwmSetWindowAttribute(IntPtr h,int a,ref int v,int s);}' } catch {}

# ---------- desenho ----------
$VERDE  = [System.Drawing.Color]::FromArgb(14, 106, 64)
$VERDE2 = [System.Drawing.Color]::FromArgb(20, 150, 90)
$CINZA  = [System.Drawing.Color]::FromArgb(228, 238, 232)
function Caminho($x, $y, $w, $h, $r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = [Math]::Min(2 * $r, [Math]::Min($w, $h))
    if ($d -lt 1) { $p.AddRectangle((New-Object System.Drawing.RectangleF($x, $y, $w, $h))); return ,$p }
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure()
    return ,$p
}
function Painel($x, $y, $w, $h) {   # painel com fundo branco e desenho sem tremer
    $p = New-Object System.Windows.Forms.Panel; $p.SetBounds($x, $y, $w, $h); $p.BackColor = 'White'
    [System.Windows.Forms.Control].GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic,Instance').SetValue($p, $true, $null)
    return $p
}
function Rotulo($txt, $x, $y, $w, $h, $tam, $neg, $cor, $fundo) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $txt; $l.SetBounds($x, $y, $w, $h); $l.ForeColor = $cor; $l.BackColor = $fundo
    $l.Font = New-Object System.Drawing.Font('Segoe UI', $tam, $(if ($neg) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
    return $l
}

# ---------- janela (sem a moldura do Windows, cantos redondos, cabeçalho verde) ----------
$f = New-Object System.Windows.Forms.Form
$f.Text = 'Imóveis 3D · Atualização'; $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'
$f.ClientSize = New-Object System.Drawing.Size(480, 230); $f.BackColor = 'White'; $f.TopMost = $true
$topo = New-Object System.Windows.Forms.Panel; $topo.SetBounds(0, 0, 480, 70); $topo.BackColor = $VERDE
$tit = Rotulo 'Imóveis 3D' 22 12 400 32 16 $true 'White' $VERDE
$sub = Rotulo 'Atualização' 24 42 300 20 9 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$xx  = Rotulo '✕' 446 10 24 24 11 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$xx.Cursor = 'Hand'; $xx.Add_Click({ $f.Close() })
$topo.Controls.AddRange(@($tit, $sub, $xx))

$chk = Painel 22 88 34 34; $chk.Visible = $false        # ✓ verde (maior)
$chk.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.FillEllipse((New-Object System.Drawing.SolidBrush($VERDE2)), 1, 1, 31, 31)
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString('✓', (New-Object System.Drawing.Font('Segoe UI Symbol', 15, [System.Drawing.FontStyle]::Bold)), [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 0, 33, 34)), $sf) })
$msg = Rotulo 'Procurando atualização…' 22 94 340 26 11.5 $true ([System.Drawing.Color]::FromArgb(16, 36, 26)) 'White'
$pct = Rotulo '0%' 370 94 86 26 12 $true $VERDE2 'White'; $pct.TextAlign = 'TopRight'

$script:vis = 0.0                                          # o que a barra mostra (desliza até o alvo)
$trilho = Painel 24 132 432 10
$trilho.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'
    $w = $trilho.Width; $h = $trilho.Height
    $g.FillPath((New-Object System.Drawing.SolidBrush($CINZA)), (Caminho 0 0 ($w - 1) ($h - 1) 5))
    $c = ($w - 1) * $script:vis / 100
    if ($c -gt 0.5) { $g.FillPath((New-Object System.Drawing.SolidBrush($VERDE2)), (Caminho 0 0 ([Math]::Max($c, $h - 1)) ($h - 1) 5)) } })
$det = Rotulo '' 22 150 440 32 8.5 $false ([System.Drawing.Color]::FromArgb(110, 125, 117)) 'White'

$ok = Painel 356 180 100 34; $ok.Visible = $false; $ok.Cursor = 'Hand'   # botão OK verde, texto no centro
$ok.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.FillPath((New-Object System.Drawing.SolidBrush($VERDE)), (Caminho 0 0 99 33 17))
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString('OK', (New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)), [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 0, 100, 34)), $sf) })
$ok.Add_Click({ $f.Close() })
$f.KeyPreview = $true
$f.Add_KeyDown({ if ($ok.Visible -and ($_.KeyCode -eq 'Enter' -or $_.KeyCode -eq 'Escape')) { $f.Close() } })

$f.Controls.AddRange(@($topo, $chk, $msg, $pct, $trilho, $det, $ok))
$f.Show(); [System.Windows.Forms.Application]::DoEvents()
# cantos redondos e lisos do próprio Windows 11; no Windows 10 recorta (fica um pouco serrilhado)
$liso = $false
try { $v = 2; $liso = ([Dwm]::DwmSetWindowAttribute($f.Handle, 33, [ref]$v, 4) -eq 0) } catch {}
if (-not $liso) { $f.Region = New-Object System.Drawing.Region((Caminho 0 0 480 230 16)) }

# ---------- barra ----------
function Mostrar($p) {
    $script:vis = [Math]::Max(0, [Math]::Min(100, $p)); $pct.Text = ('{0}%' -f [int][Math]::Floor($script:vis))
    $trilho.Invalidate(); [System.Windows.Forms.Application]::DoEvents()
}
# um passo da barra deslizando em direção ao alvo
function Passo($alvo) { if ($alvo -gt $script:vis) { Mostrar ([Math]::Min($alvo, $script:vis + ($alvo - $script:vis) * 0.18 + 0.05)) } else { [System.Windows.Forms.Application]::DoEvents() }; Start-Sleep -Milliseconds 30 }
function Ate($alvo) { while ($script:vis -lt $alvo - 0.01 -and $f.Visible) { Passo $alvo } }
function Texto($m, $d) { if ($null -ne $m) { $msg.Text = $m }; if ($null -ne $d) { $det.Text = $d }; [System.Windows.Forms.Application]::DoEvents() }
# fim: mostra o resultado e espera o OK (não abre o programa de novo)
function Fim($texto, $detalhe, $deuCerto) {
    if ($deuCerto) { Ate 100; $chk.Visible = $true; $msg.Left = 64 } else { $pct.Text = '' }
    Texto $texto $detalhe; $ok.Visible = $true; $f.Activate()
    while ($f.Visible) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 30 }
    exit
}
function Bonita($v) {   # 2026.12.18-18:50  ->  18/12/2026 às 18:50
    if ($v -match '^(\d{4})\.(\d{2})\.(\d{2})-(\d{2}):?(\d{2})$') { return "$($Matches[3])/$($Matches[2])/$($Matches[1]) às $($Matches[4]):$($Matches[5])" }
    return $v
}

# ---------- 1. versão ----------
$atual = if (Test-Path "$site\versao.txt") { (Get-Content "$site\versao.txt" -Raw).Trim() } else { '0' }
Texto 'Verificando…' ("Versão instalada: " + (Bonita $atual))
try { $nova = (New-Object System.Net.WebClient).DownloadString("$raw/versao.txt?t=$([DateTime]::Now.Ticks)").Trim() }
catch { Fim 'Sem internet no momento' ("O Imóveis 3D continua funcionando com a versão de " + (Bonita $atual) + ".") $false }

if ($nova -eq $atual) {
    # já atualizado: a barra desliza até 100% em uns 3 segundos
    $t0 = Get-Date
    while ($f.Visible) {
        $t = ((Get-Date) - $t0).TotalSeconds / 3; if ($t -ge 1) { break }
        Mostrar (100 * $t * $t * (3 - 2 * $t)); Start-Sleep -Milliseconds 25
    }
    Fim 'Já está atualizado' ("Versão de " + (Bonita $atual)) $true
}

# ---------- 2. download (a barra acompanha o download de verdade) ----------
$tmp = Join-Path $env:TEMP ('imoveis3d_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'pacote.zip'; $url = "$raw/pacote.zip?t=$([DateTime]::Now.Ticks)"
    $total = 0
    try { $rq = [System.Net.WebRequest]::Create($url); $rq.Method = 'HEAD'; $rs = $rq.GetResponse(); $total = $rs.ContentLength; $rs.Close() } catch {}
    if ($total -le 0) { $total = 13MB }
    Texto 'Baixando a versão nova…' ''
    $dl = New-Object System.Net.WebClient
    $dl.DownloadFileAsync([Uri]$url, $zip)
    while ($dl.IsBusy) {
        $b = 0; if (Test-Path $zip) { $b = (Get-Item $zip).Length }
        Texto $null ('{0:N1} de {1:N1} MB' -f ($b / 1MB), ($total / 1MB))
        Passo (5 + 80 * [Math]::Min(1, $b / $total))
    }
    if (-not (Test-Path $zip) -or (Get-Item $zip).Length -lt 100KB) { throw 'o download não terminou' }
    Ate 85

    # ---------- 3. abrir o pacote ----------
    Texto 'Preparando os arquivos…' ''
    Ate 88
    Expand-Archive $zip -DestinationPath $tmp -Force
    $novoSite = Get-ChildItem $tmp -Directory | ForEach-Object { Join-Path $_.FullName 'site' } | Where-Object { Test-Path "$_\index.html" } | Select-Object -First 1
    if (-not $novoSite) { throw 'o pacote baixado não tem a pasta site' }
    $novoBase = Split-Path $novoSite -Parent
    Get-ChildItem $novoBase -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
    Ate 93

    # ---------- 4. trocar (a versão atual fica guardada em site_anterior) ----------
    # o servidor pode continuar aberto: ele lê os arquivos do disco a cada pedido
    Texto 'Instalando…' ''
    $ant = Join-Path $base 'site_anterior'
    if (Test-Path $ant) { Remove-Item $ant -Recurse -Force }
    Move-Item $site $ant
    Copy-Item $novoSite -Destination $site -Recurse   # copiar (e não mover): o TEMP pode estar em outro disco
    # o programa (abrir/atualizar) também vem atualizado; este script já está na memória, então pode ser trocado
    Copy-Item (Join-Path $novoBase 'programa\*') -Destination (Join-Path $base 'programa') -Recurse -Force
    Get-ChildItem $novoBase -Filter '*.vbs' | Copy-Item -Destination $base -Force
    Ate 98

    Fim 'Atualizado!' ("Versão de " + (Bonita $nova) + ". Se o Imóveis 3D estiver aberto, feche e abra de novo.") $true
} catch {
    if (-not (Test-Path $site) -and (Test-Path (Join-Path $base 'site_anterior'))) { Move-Item (Join-Path $base 'site_anterior') $site }
    Fim 'Não deu para atualizar' "$($_.Exception.Message). Nada foi perdido: a versão de $(Bonita $atual) continua aqui." $false
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
