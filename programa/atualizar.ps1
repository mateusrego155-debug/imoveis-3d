# Imóveis 3D - atualizar pelo GitHub, com janela e barra de progresso
# Compara a versão daqui com a do GitHub; se tiver nova, baixa, guarda a atual em "site_anterior" e troca.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo = 'mateusrego155-debug/imoveis-3d'
$base = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$site = Join-Path $base 'site'
$ESTIMADO = 13MB   # o GitHub não informa o tamanho do pacote; usado só para a barra andar durante o download

# ---------- janela ----------
$f = New-Object System.Windows.Forms.Form
$f.Text = 'Imóveis 3D · Atualização'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
$f.StartPosition = 'CenterScreen'; $f.ClientSize = New-Object System.Drawing.Size(460, 190); $f.BackColor = 'White'; $f.TopMost = $true
$tit = New-Object System.Windows.Forms.Label
$tit.Text = 'Imóveis 3D · Teresina'; $tit.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$tit.ForeColor = [System.Drawing.Color]::FromArgb(14, 106, 64); $tit.SetBounds(24, 18, 420, 32)
$msg = New-Object System.Windows.Forms.Label
$msg.Text = 'Procurando atualização…'; $msg.Font = New-Object System.Drawing.Font('Segoe UI', 10); $msg.SetBounds(24, 56, 420, 22)
$bar = New-Object System.Windows.Forms.ProgressBar
$bar.SetBounds(24, 84, 360, 22); $bar.Minimum = 0; $bar.Maximum = 100; $bar.Style = 'Continuous'
$pct = New-Object System.Windows.Forms.Label
$pct.Text = '0%'; $pct.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold); $pct.SetBounds(392, 86, 50, 22)
$det = New-Object System.Windows.Forms.Label
$det.Text = ''; $det.Font = New-Object System.Drawing.Font('Segoe UI', 8.5); $det.ForeColor = 'Gray'; $det.SetBounds(24, 112, 420, 30)
$ok = New-Object System.Windows.Forms.Button
$ok.Text = 'OK'; $ok.SetBounds(356, 146, 86, 30); $ok.Visible = $false; $ok.Add_Click({ $f.Close() })
$f.Controls.AddRange(@($tit, $msg, $bar, $pct, $det, $ok)); $f.AcceptButton = $ok
$f.Show(); [System.Windows.Forms.Application]::DoEvents()

function Passo($p, $texto, $detalhe) {
    $p = [Math]::Max(0, [Math]::Min(100, [int]$p))
    $bar.Value = $p; $pct.Text = "$p%"
    if ($null -ne $texto) { $msg.Text = $texto }
    if ($null -ne $detalhe) { $det.Text = $detalhe }
    [System.Windows.Forms.Application]::DoEvents()
}
# mostra o resultado e espera o OK (não abre o programa de novo)
function Fim($texto, $detalhe, $cheio) {
    if ($cheio) { Passo 100 $texto $detalhe } else { $msg.Text = $texto; $det.Text = $detalhe }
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
if ($nova -eq $atual) { Fim 'Já está atualizado.' "Versão $atual" $true }

# ---------- 2. download ----------
$tmp = Join-Path $env:TEMP ('imoveis3d_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'novo.zip'
    Passo 5 "Baixando a versão $nova…" ''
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

    Fim "Atualizado para a versão $nova." 'Se o Imóveis 3D estiver aberto, feche e abra de novo para ver as novidades.' $true
} catch {
    if (-not (Test-Path $site) -and (Test-Path (Join-Path $base 'site_anterior'))) { Move-Item (Join-Path $base 'site_anterior') $site }
    Fim 'Não deu para atualizar.' "$($_.Exception.Message). Nada foi perdido: a versão $atual continua aqui." $false
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
