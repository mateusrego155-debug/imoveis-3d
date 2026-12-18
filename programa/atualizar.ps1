# Imóveis 3D - atualizar pelo GitHub, com janela e barra de progresso
# Compara a versão daqui com a do GitHub; se tiver nova, baixa, guarda a atual em "site_anterior" e troca.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo = 'mateusrego155-debug/imoveis-3d'
$base = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$site = Join-Path $base 'site'
$ESTIMADO = 13MB   # o GitHub não informa o tamanho do pacote; usado só para a barra andar durante o download

# ---------- janela (sem borda do Windows, cantos arredondados, cabeçalho verde) ----------
$VERDE = [System.Drawing.Color]::FromArgb(14, 106, 64); $VERDE2 = [System.Drawing.Color]::FromArgb(20, 150, 90)
function Arred($ctl, $r) {
    $w = $ctl.Width; $h = $ctl.Height; $d = 2 * $r
    if ($w -lt $d -or $h -lt $d) { $ctl.Region = $null; return }
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc(0, 0, $d, $d, 180, 90); $p.AddArc($w - $d, 0, $d, $d, 270, 90)
    $p.AddArc($w - $d, $h - $d, $d, $d, 0, 90); $p.AddArc(0, $h - $d, $d, $d, 90, 90); $p.CloseFigure()
    $ctl.Region = New-Object System.Drawing.Region($p)
}
function Rotulo($txt, $x, $y, $w, $h, $tam, $neg, $cor, $fundo) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $txt; $l.SetBounds($x, $y, $w, $h); $l.ForeColor = $cor; $l.BackColor = $fundo
    $l.Font = New-Object System.Drawing.Font('Segoe UI', $tam, $(if ($neg) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
    $l
}
$f = New-Object System.Windows.Forms.Form
$f.Text = 'Imóveis 3D · Atualização'; $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'
$f.ClientSize = New-Object System.Drawing.Size(480, 230); $f.BackColor = 'White'; $f.TopMost = $true
$topo = New-Object System.Windows.Forms.Panel; $topo.SetBounds(0, 0, 480, 70); $topo.BackColor = $VERDE
$tit = Rotulo 'Imóveis 3D · Teresina' 22 12 400 32 16 $true 'White' $VERDE
$sub = Rotulo 'Atualização' 24 42 300 20 9 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$x = Rotulo '✕' 446 10 24 24 11 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$x.Cursor = 'Hand'; $x.Add_Click({ $f.Close() })
$topo.Controls.AddRange(@($tit, $sub, $x))
$chk = Rotulo '✓' 24 92 26 26 12 $true 'White' $VERDE2; $chk.TextAlign = 'MiddleCenter'; $chk.Visible = $false
$msg = Rotulo 'Procurando atualização…' 22 94 340 24 11.5 $true ([System.Drawing.Color]::FromArgb(16, 36, 26)) 'White'
$pct = Rotulo '0%' 370 94 86 24 12 $true $VERDE2 'White'; $pct.TextAlign = 'TopRight'
$trilho = New-Object System.Windows.Forms.Panel; $trilho.SetBounds(24, 130, 432, 10); $trilho.BackColor = [System.Drawing.Color]::FromArgb(228, 238, 232)
$cheio = New-Object System.Windows.Forms.Panel; $cheio.SetBounds(0, 0, 0, 10); $cheio.BackColor = $VERDE2; $trilho.Controls.Add($cheio)
$det = Rotulo '' 22 148 440 34 8.5 $false ([System.Drawing.Color]::FromArgb(110, 125, 117)) 'White'
$ok = New-Object System.Windows.Forms.Button
$ok.Text = 'OK'; $ok.SetBounds(356, 180, 100, 34); $ok.FlatStyle = 'Flat'; $ok.FlatAppearance.BorderSize = 0
$ok.BackColor = $VERDE; $ok.ForeColor = 'White'; $ok.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$ok.Cursor = 'Hand'; $ok.Visible = $false; $ok.Add_Click({ $f.Close() })
$f.Controls.AddRange(@($topo, $chk, $msg, $pct, $trilho, $det, $ok)); $f.AcceptButton = $ok
Arred $f 16; Arred $trilho 5; Arred $chk 13; Arred $ok 17
$f.Show(); [System.Windows.Forms.Application]::DoEvents()

function Passo($p, $texto, $detalhe) {
    $p = [Math]::Max(0, [Math]::Min(100, [int]$p))
    $cheio.Width = [int]($trilho.Width * $p / 100); Arred $cheio 5; $pct.Text = "$p%"
    if ($null -ne $texto) { $msg.Text = $texto }
    if ($null -ne $detalhe) { $det.Text = $detalhe }
    [System.Windows.Forms.Application]::DoEvents()
}
# mostra o resultado e espera o OK (não abre o programa de novo)
function Fim($texto, $detalhe, $deuCerto) {
    if ($deuCerto) { Passo 100 $texto $detalhe; $chk.Visible = $true; $msg.Left = 58 }
    else { $msg.Text = $texto; $det.Text = $detalhe; $pct.Text = '' }
    $ok.Visible = $true; $ok.Focus() | Out-Null
    while ($f.Visible) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 40 }
    exit
}

# ---------- 1. versão ----------
$atual = if (Test-Path "$site\versao.txt") { (Get-Content "$site\versao.txt" -Raw).Trim() } else { '0' }
Passo 2 'Procurando atualização…' "Versão instalada: $atual"
try {
    $wc = New-Object System.Net.WebClient
    $nova = $wc.DownloadString("https://raw.githubusercontent.com/$repo/main/versao.txt?t=$([DateTime]::Now.Ticks)").Trim()
} catch {
    Fim 'Não consegui procurar atualização (sem internet?).' "O Imóveis 3D continua funcionando com a versão $atual." $false
}
if ($nova -eq $atual) { Fim 'Já está atualizado' "Versão $atual" $true }

# ---------- 2. download ----------
$tmp = Join-Path $env:TEMP ('imoveis3d_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'novo.zip'
    Passo 5 'Baixando a versão nova…' ''
    $dl = New-Object System.Net.WebClient
    $dl.DownloadFileAsync([Uri]"https://github.com/$repo/archive/refs/heads/main.zip", $zip)
    while ($dl.IsBusy) {
        $mb = 0; if (Test-Path $zip) { $mb = (Get-Item $zip).Length }
        Passo (5 + 80 * [Math]::Min(0.97, $mb / $ESTIMADO)) $null ('{0:N1} MB baixados' -f ($mb / 1MB))
        Start-Sleep -Milliseconds 100
    }
    if (-not (Test-Path $zip) -or (Get-Item $zip).Length -lt 100KB) { throw 'o download não terminou' }

    # ---------- 3. abrir o pacote ----------
    Passo 86 'Preparando os arquivos…' ''
    Expand-Archive $zip -DestinationPath $tmp -Force
    $novoSite = Get-ChildItem $tmp -Directory | ForEach-Object { Join-Path $_.FullName 'site' } | Where-Object { Test-Path "$_\index.html" } | Select-Object -First 1
    if (-not $novoSite) { throw 'o pacote baixado não tem a pasta site' }
    $novoBase = Split-Path $novoSite -Parent
    Get-ChildItem $novoBase -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

    # ---------- 4. trocar (a versão atual fica guardada em site_anterior) ----------
    # o servidor pode continuar aberto: ele lê os arquivos do disco a cada pedido
    Passo 94 'Instalando…' ''
    $ant = Join-Path $base 'site_anterior'
    if (Test-Path $ant) { Remove-Item $ant -Recurse -Force }
    Move-Item $site $ant
    Copy-Item $novoSite -Destination $site -Recurse   # copiar (e não mover): o TEMP pode estar em outro disco
    # o programa (abrir/atualizar) também vem atualizado; este script já está na memória, então pode ser trocado
    Copy-Item (Join-Path $novoBase 'programa\*') -Destination (Join-Path $base 'programa') -Recurse -Force
    Get-ChildItem $novoBase -Filter '*.vbs' | Copy-Item -Destination $base -Force

    Fim 'Atualizado!' "Versão $nova. Se o Imóveis 3D estiver aberto, feche e abra de novo." $true
} catch {
    if (-not (Test-Path $site) -and (Test-Path (Join-Path $base 'site_anterior'))) { Move-Item (Join-Path $base 'site_anterior') $site }
    Fim 'Não deu para atualizar.' "$($_.Exception.Message). Nada foi perdido: a versão $atual continua aqui." $false
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
