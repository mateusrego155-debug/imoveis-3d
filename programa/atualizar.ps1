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

# identidade própria na barra de tarefas (não se mistura com o PowerShell); tem que vir antes de criar a janela
try {
    Add-Type 'using System;using System.Runtime.InteropServices;public static class AppId{[DllImport("shell32.dll",CharSet=CharSet.Unicode)]public static extern int SetCurrentProcessExplicitAppUserModelID(string id);}'
    [void][AppId]::SetCurrentProcessExplicitAppUserModelID('Imoveis3D.Atualizacao')
} catch {}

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
# sem minimizar: a janela sem moldura não voltava da barra de tarefas
$f = New-Object System.Windows.Forms.Form; $f.MinimizeBox = $false
try { $f.Icon = New-Object System.Drawing.Icon((Join-Path $PSScriptRoot 'icone-th.ico')) } catch {}
$f.Text = 'Imóveis 3D'; $f.FormBorderStyle = 'None'; $f.StartPosition = 'CenterScreen'
$f.ClientSize = New-Object System.Drawing.Size(480, 230); $f.BackColor = 'White'; $f.TopMost = $true
$topo = New-Object System.Windows.Forms.Panel; $topo.SetBounds(0, 0, 480, 70); $topo.BackColor = $VERDE
$tit = Rotulo 'Imóveis 3D' 22 12 400 32 16 $true 'White' $VERDE
$sub = Rotulo 'Atualização' 24 42 300 20 9 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$xx  = Rotulo '✕' 446 10 24 24 11 $false ([System.Drawing.Color]::FromArgb(190, 230, 205)) $VERDE
$xx.Cursor = 'Hand'; $xx.Add_Click({ $f.Close() })
$topo.Controls.AddRange(@($tit, $sub, $xx))
# arrastar a janela pelo cabeçalho verde
$script:pega = $null
foreach ($c in @($topo, $tit, $sub)) {
    $c.Add_MouseDown({ if ($_.Button -eq 'Left') { $script:pega = [System.Windows.Forms.Cursor]::Position; $script:ori = $f.Location } })
    $c.Add_MouseMove({ if ($script:pega) { $p = [System.Windows.Forms.Cursor]::Position; $f.Location = New-Object System.Drawing.Point(($script:ori.X + $p.X - $script:pega.X), ($script:ori.Y + $p.Y - $script:pega.Y)) } })
    $c.Add_MouseUp({ $script:pega = $null })
}

$chk = Painel 22 88 34 34; $chk.Visible = $false        # ✓ verde (maior)
$chk.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $d = [Math]::Min($chk.Width, $chk.Height) - 3; $g.FillEllipse((New-Object System.Drawing.SolidBrush($VERDE2)), 1, 1, $d, $d)
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString('✓', (New-Object System.Drawing.Font('Segoe UI Symbol', 15, [System.Drawing.FontStyle]::Bold)), [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 0, ($d + 2), ($d + 3))), $sf) })
$msg = Rotulo 'Procurando atualização…' 22 95 436 26 10.5 $true ([System.Drawing.Color]::FromArgb(16, 36, 26)) 'White'
$pct = Rotulo '0%' 376 148 80 24 11 $true $VERDE2 'White'   # embaixo da barra, à direita: a frase usa a linha de cima inteira; $pct.TextAlign = 'TopRight'

$script:vis = 0.0                                          # o que a barra mostra (desliza até o alvo)
$trilho = Painel 24 132 432 10
$trilho.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'
    $w = $trilho.Width; $h = $trilho.Height
    $g.FillPath((New-Object System.Drawing.SolidBrush($CINZA)), (Caminho 0 0 ($w - 1) ($h - 1) 5))
    $c = ($w - 1) * $script:vis / 100
    if ($c -gt 0.5) { $g.FillPath((New-Object System.Drawing.SolidBrush($VERDE2)), (Caminho 0 0 ([Math]::Max($c, $h - 1)) ($h - 1) 5)) } })
$det = Rotulo '' 22 150 350 32 8.5 $false ([System.Drawing.Color]::FromArgb(110, 125, 117)) 'White'

$ok = Painel 356 182 100 34; $ok.Visible = $false; $ok.Cursor = 'Hand'   # botão OK verde, texto no centro
$ok.Add_Paint({ $g = $_.Graphics; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $w = $ok.Width; $h = $ok.Height; $g.FillPath((New-Object System.Drawing.SolidBrush($VERDE)), (Caminho 0 0 ($w - 1) ($h - 1) (($h - 1) / 2)))
    $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString('OK', (New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)), [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 0, $w, $h)), $sf) })
$ok.Add_Click({ $f.Close() })
$f.KeyPreview = $true
$f.Add_KeyDown({ if ($ok.Visible -and ($_.KeyCode -eq 'Enter' -or $_.KeyCode -eq 'Escape')) { $f.Close() } })

$f.Controls.AddRange(@($topo, $chk, $msg, $pct, $trilho, $det, $ok))
$f.Show(); [System.Windows.Forms.Application]::DoEvents()
$f.TopMost = $false   # abre na frente, mas dá para usar outra janela por cima
# cantos redondos e lisos do próprio Windows 11; no Windows 10 recorta (fica um pouco serrilhado)
$liso = $false
try { $v = 2; $liso = ([Dwm]::DwmSetWindowAttribute($f.Handle, 33, [ref]$v, 4) -eq 0) } catch {}
if (-not $liso) { $f.Region = New-Object System.Drawing.Region((Caminho 0 0 480 230 16)) }

# frases que vão aparecendo (em ordem aleatória) no lugar do texto principal enquanto carrega
$FRASES = @(
    'Ajustando o que você esqueceu de ajustar.', 'Procurando aquele detalhe que ninguém vai notar.',
    'Transformando ideias em problemas tridimensionais.', 'Alinhando os planetas... e os objetos.',
    'Conferindo se está tudo no eixo.', 'Seu projeto está tomando forma. Tenha fé.',
    'Calculando quantas horas você vai perder nisso.', 'Mais um arquivo salvo como "final_agora_vai_3".',
    'Corrigindo erros que nem você sabia que existiam.', 'A geometria não mente. Você que modelou errado.',
    'Polígonos em reunião...', 'Vértices trabalhando.', 'Quase lá... talvez.', 'Aguenta, máquina!', 'Magia em 3D.',
    'Respire. Está carregando.', 'Um triângulo de cada vez.', 'Ligando os pixels.', 'Organizando a bagunça.',
    'Fazendo o impossível parecer simples.')
$script:fila = @(); $script:troca = [DateTime]::MinValue
function Frase {
    if ((Get-Date) -lt $script:troca) { return }
    if ($script:fila.Count -eq 0) { $script:fila = @($FRASES | Get-Random -Count $FRASES.Count) }   # embaralha; não repete até passar por todas
    $msg.Text = $script:fila[0]; $script:fila = @($script:fila | Select-Object -Skip 1); $script:troca = (Get-Date).AddSeconds(2.6)
}

# ---------- barra ----------
function Mostrar($p) {
    $script:vis = [Math]::Max(0.0, [Math]::Min(100.0, $p)); $pct.Text = ('{0}%' -f [int][Math]::Floor($script:vis))
    $trilho.Invalidate(); Frase; [System.Windows.Forms.Application]::DoEvents()
}
# um passo da barra deslizando em direção ao alvo
# números quebrados sempre como [double]: com inteiro o PowerShell arredonda e a barra nunca sai do lugar
function Passo([double]$alvo) { if ($alvo -gt $script:vis) { Mostrar ([Math]::Min($alvo, $script:vis + ($alvo - $script:vis) * 0.18 + 0.05)) } else { [System.Windows.Forms.Application]::DoEvents() }; Start-Sleep -Milliseconds 30 }
function Ate($alvo) { while ($script:vis -lt $alvo - 0.01 -and $f.Visible) { Passo $alvo } }
function Texto($m, $d) { if ($null -ne $m) { $msg.Text = $m }; if ($null -ne $d) { $det.Text = $d }; [System.Windows.Forms.Application]::DoEvents() }
# depois de atualizar: abre a tela "O que tem de novo" (uma vez por versão das novidades)
function Tem-Novidade {
    try {
        $n = (Get-Content (Join-Path $site 'novidades\novidades.json') -Raw -Encoding UTF8 | ConvertFrom-Json).versao
        $m = Join-Path $env:LOCALAPPDATA 'Imoveis3D\novidades-mostradas.txt'
        return [bool]$n -and (-not (Test-Path $m) -or (Get-Content $m -Raw).Trim() -ne $n)
    } catch { return $false }
}
function Mostrar-Novidades {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $PSScriptRoot 'servidor.ps1') + '" -Novidades')
}
# fim: mostra o resultado e espera o OK (não abre o programa de novo)
function Fim($texto, $detalhe, $deuCerto) {
    if ($deuCerto) {
        $lim = (Get-Date).AddSeconds(1.5); while ($script:vis -lt 99.99 -and $f.Visible -and (Get-Date) -lt $lim) { Passo 100 }
        Mostrar 100; $chk.Visible = $true; $msg.Left = $chk.Right + 8 } else { $pct.Text = '' }
    $nov = $deuCerto -and (Tem-Novidade)
    if ($nov) {   # sem precisar de OK: a tela de novidades abre e esta fecha sozinha
        Texto $texto 'Abrindo o que tem de novo…'; try { Mostrar-Novidades } catch { $nov = $false }
    }
    if ($nov) { $lim = (Get-Date).AddSeconds(2.5); while ($f.Visible -and (Get-Date) -lt $lim) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 30 }; $f.Close() }
    else { Texto $texto $detalhe; $ok.Visible = $true; $f.Activate() }
    while ($f.Visible) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 30 }
    # só depois de a janela fechar: apagar os temporários pode demorar (antivírus) e prendia a barra em 99%
    if ($temp) { try { [IO.Directory]::Delete($temp, $true) } catch {} }
    exit
}
# tempo que falta, pelo ritmo até agora: "8 segundos restantes", "1 min e 20 s restantes"
function Resta($feito, $total, $desde) {
    $pas = ((Get-Date) - $desde).TotalSeconds
    if ($feito -le 0 -or $pas -lt 0.8) { return 'calculando o tempo…' }
    $r = [Math]::Ceiling($pas * ($total - $feito) / $feito)
    if ($r -le 1) { return '1 segundo restante' }
    if ($r -lt 60) { return "$r segundos restantes" }
    return ('{0} min e {1} s restantes' -f [Math]::Floor($r / 60), ($r % 60))
}
# baixa em pedaços de 64 KB, atualizando barra, MB e tempo restante a cada pedaço
function Baixar($u, $dest, $antes, $total, $t0, $rot, $de, $ate) {
    $rq = [System.Net.WebRequest]::Create($u); $rq.Timeout = 30000; $rs = $rq.GetResponse()
    if ($total -le 0) { $total = [Math]::Max(1, $rs.ContentLength) }
    $in = $rs.GetResponseStream(); $out = [IO.File]::Create($dest); $buf = New-Object byte[] 65536; $b = $antes; $ult = [DateTime]::MinValue
    try {
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
            $out.Write($buf, 0, $n); $b += $n
            if (((Get-Date) - $ult).TotalMilliseconds -gt 80) { $ult = Get-Date
                Texto $null ('{0}: {1:N1} de {2:N1} MB · {3}' -f $rot, ($b / 1MB), ($total / 1MB), (Resta $b $total $t0))
                Mostrar ($de + ($ate - $de) * [Math]::Min(1.0, $b / $total)) }
        }
    } finally { $out.Close(); $in.Close(); $rs.Close() }
    return $b
}
function Bonita($v) {   # 2026.12.18-18:50  ->  18/12/2026 às 18:50
    if ($v -match '^(\d{4})\.(\d{2})\.(\d{2})-(\d{2}):?(\d{2})$') { return "$($Matches[3])/$($Matches[2])/$($Matches[1]) às $($Matches[4]):$($Matches[5])" }
    return $v
}

# ---------- 1. versão ----------
$atual = if (Test-Path "$site\versao.txt") { (Get-Content "$site\versao.txt" -Raw).Trim() } else { '0' }
Texto 'Verificando…' ("Versão instalada: " + (Bonita $atual))
# consulta a versão sem travar a janela: a barra já vai andando enquanto espera a resposta
$nova = $null; $t0 = Get-Date
try {
    $tarefa = (New-Object System.Net.WebClient).DownloadStringTaskAsync([Uri]"$raw/versao.txt?t=$([DateTime]::Now.Ticks)")
    while (-not $tarefa.IsCompleted -and $f.Visible) {
        $seg = ((Get-Date) - $t0).TotalSeconds; if ($seg -gt 25) { break }
        Mostrar (60 * (1 - [Math]::Exp(-$seg / 0.8))); Start-Sleep -Milliseconds 25
    }
    if ($tarefa.IsCompleted -and -not $tarefa.IsFaulted) { $nova = $tarefa.Result.Trim() }
} catch {}
if (-not $nova) { Fim 'Sem internet no momento' ("O Imóveis 3D continua funcionando com a versão de " + (Bonita $atual) + ".") $false }

# igual ou mais antiga (cópia antiga em cache do GitHub): não troca, para nunca voltar versão
if ($nova -eq $atual -or [string]::CompareOrdinal($nova, $atual) -lt 0) {
    # já atualizado: termina a barra em menos de 1 segundo
    $ini = $script:vis; $t0 = Get-Date
    while ($f.Visible) {
        $t = ((Get-Date) - $t0).TotalSeconds / 0.8; if ($t -ge 1) { break }
        Mostrar ($ini + (100 - $ini) * (1 - (1 - $t) * (1 - $t))); Start-Sleep -Milliseconds 20
    }
    Fim 'Já está atualizado' ("Versão de " + (Bonita $atual)) $true
}

# ---------- 2. rápido: baixa só os arquivos que mudaram (pela lista do GitHub) ----------
$tmp = Join-Path $env:TEMP ('imoveis3d_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null; $temp = $tmp   # $temp: tudo que a faxina do fim apaga
try {
    Texto $null 'Vendo o que mudou…'
    $man = (New-Object System.Net.WebClient).DownloadString("$raw/manifesto.txt?t=$([DateTime]::Now.Ticks)")
    $lista = @(); $bytes = 0
    foreach ($ln in ($man -split "`n")) {
        $ln = $ln.Trim(); if (-not $ln) { continue }
        $pp = $ln.Split(' ', 3); $tam = [long]$pp[1]; $loc = Join-Path $base ($pp[2] -replace '/', '\')
        $igual = (Test-Path $loc -PathType Leaf) -and ((Get-Item $loc).Length -eq $tam) -and ((Get-FileHash $loc -Algorithm SHA256).Hash -eq $pp[0].ToUpper())
        if (-not $igual) { $lista += , @($pp[0], $tam, $pp[2]); $bytes += $tam }
        [System.Windows.Forms.Application]::DoEvents()
    }
    # muita coisa mudou: o pacote inteiro (um arquivo só) sai mais rápido
    if ($lista.Count -eq 0 -or $lista.Count -gt 40) { throw 'usar o pacote' }
    $feito = 0; $t0 = Get-Date
    foreach ($it in $lista) {
        $dest = Join-Path $tmp ($it[2] -replace '/', '\'); New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        $u = "$raw/" + (($it[2] -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/') + "?t=$([DateTime]::Now.Ticks)"
        [void](Baixar $u $dest $feito ([Math]::Max($bytes, 1)) $t0 'Baixando o que mudou' 5 90)
        if ((Get-FileHash $dest -Algorithm SHA256).Hash -ne $it[0].ToUpper()) { throw 'arquivo baixado diferente' }   # GitHub ainda com cópia velha
        $feito += $it[1]
    }
    Ate 90; $k = 0
    foreach ($it in $lista) {   # na ordem da lista: o versao.txt vai por último
        $r = $it[2] -replace '/', '\'; $alvo = Join-Path $base $r
        New-Item -ItemType Directory -Force (Split-Path $alvo) | Out-Null
        Copy-Item (Join-Path $tmp $r) $alvo -Force; $k++
        Texto $null ('Instalando: {0} de {1} arquivos' -f $k, $lista.Count); Mostrar (90 + 9 * $k / $lista.Count)
    }
    Fim 'Atualizado!' ("Versão de " + (Bonita $nova) + " (baixou só " + $lista.Count + " arquivo" + $(if ($lista.Count -gt 1) { 's' } else { '' }) + "). Se o Imóveis 3D estiver aberto, feche e abra de novo.") $true
} catch {
    # qualquer problema: segue pelo pacote inteiro, como antes
    $tmp = Join-Path $tmp 'pacote'; New-Item -ItemType Directory -Force $tmp | Out-Null
}

# ---------- 2b. pacote inteiro (a barra acompanha o download de verdade) ----------
try {
    $zip = Join-Path $tmp 'pacote.zip'; $url = "$raw/pacote.zip?t=$([DateTime]::Now.Ticks)"
    Texto $null 'Baixando a versão nova…'
    [void](Baixar $url $zip 0 0 (Get-Date) 'Baixando a versão nova' 5 70)
    if (-not (Test-Path $zip) -or (Get-Item $zip).Length -lt 100KB) { throw 'o download não terminou' }
    Ate 70

    # ---------- 3. abrir o pacote ----------
    # abre arquivo por arquivo para a barra andar de verdade (70 a 95%) e a janela não travar
    Texto $null 'Preparando os arquivos…'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $za = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $tot = [Math]::Max(1, ($za.Entries | Measure-Object Length -Sum).Sum); $feito = 0; $i = 0; $t0 = Get-Date
        foreach ($e in $za.Entries) {
            if ($e.Name -eq '') { continue }
            $dest = [IO.Path]::GetFullPath((Join-Path $tmp $e.FullName))
            if (-not $dest.StartsWith($tmp, [StringComparison]::OrdinalIgnoreCase)) { continue }
            New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
            $feito += $e.Length; $i++
            if ($i % 4 -eq 0) { Texto $null ('Preparando os arquivos: {0} de {1} · {2}' -f $i, $za.Entries.Count, (Resta $feito $tot $t0)); Mostrar (70 + 25 * $feito / $tot) }
        }
    } finally { $za.Dispose() }
    $novoSite = Get-ChildItem $tmp -Directory | ForEach-Object { Join-Path $_.FullName 'site' } | Where-Object { Test-Path "$_\index.html" } | Select-Object -First 1
    if (-not $novoSite) { throw 'o pacote baixado não tem a pasta site' }
    $novoBase = Split-Path $novoSite -Parent
    Get-ChildItem $novoBase -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
    Ate 95

    # ---------- 4. trocar (a versão atual fica guardada em site_anterior) ----------
    # o servidor pode continuar aberto: ele lê os arquivos do disco a cada pedido
    Texto $null 'Instalando…'
    $ant = Join-Path $base 'site_anterior'
    if (Test-Path $ant) { Remove-Item $ant -Recurse -Force }
    Move-Item $site $ant; $script:trocou = $true
    # copia arquivo por arquivo (site, programa e atalhos), com a barra andando de 95 a 99%
    $arqs = @(Get-ChildItem $novoBase -Recurse -File); $k = 0
    foreach ($a in $arqs) {
        $alvo = Join-Path $base $a.FullName.Substring($novoBase.Length).TrimStart('\')
        New-Item -ItemType Directory -Force (Split-Path $alvo) | Out-Null; Copy-Item $a.FullName $alvo -Force; $k++
        if ($k % 3 -eq 0) { Texto $null ('Instalando: {0} de {1} arquivos' -f $k, $arqs.Count); Mostrar (95 + 4 * $k / $arqs.Count) }
    }
    $script:trocou = $false
    Fim 'Atualizado!' ("Versão de " + (Bonita $nova) + " (pacote completo). Se o Imóveis 3D estiver aberto, feche e abra de novo.") $true
} catch {
    if ($script:trocou -and (Test-Path (Join-Path $base 'site_anterior'))) { Remove-Item $site -Recurse -Force -ErrorAction SilentlyContinue }   # cópia pela metade: volta a anterior inteira
    if (-not (Test-Path $site) -and (Test-Path (Join-Path $base 'site_anterior'))) { Move-Item (Join-Path $base 'site_anterior') $site }
    Fim 'Não deu para atualizar' "$($_.Exception.Message). Nada foi perdido: a versão de $(Bonita $atual) continua aqui." $false
}
