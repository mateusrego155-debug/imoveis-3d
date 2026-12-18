# Imóveis 3D - atualizar pelo GitHub
# Compara a versão daqui com a do GitHub; se tiver nova, baixa, guarda a atual em "site_anterior" e troca.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo  = 'mateusrego155-debug/imoveis-3d'
$base  = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$site  = Join-Path $base 'site'
$aviso = { param($t, $i) [System.Windows.Forms.MessageBox]::Show($t, 'Imóveis 3D', 'OK', $i) | Out-Null }

$atual = if (Test-Path "$site\versao.txt") { (Get-Content "$site\versao.txt" -Raw).Trim() } else { '0' }
try {
    $nova = (Invoke-WebRequest -UseBasicParsing "https://raw.githubusercontent.com/$repo/main/versao.txt?t=$([DateTime]::Now.Ticks)").Content.Trim()
} catch {
    & $aviso "Não consegui verificar atualizações (sem internet?).`nO Imóveis 3D continua funcionando com a versão $atual." 'Warning'; exit
}
if ($nova -eq $atual) { & $aviso "Já está atualizado (versão $atual)." 'Information'; exit }

$tmp = Join-Path $env:TEMP ('imoveis3d_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'novo.zip'
    Invoke-WebRequest -UseBasicParsing "https://github.com/$repo/archive/refs/heads/main.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath $tmp -Force
    $novoSite = Get-ChildItem $tmp -Directory | ForEach-Object { Join-Path $_.FullName 'site' } | Where-Object { Test-Path "$_\index.html" } | Select-Object -First 1
    if (-not $novoSite) { throw 'o pacote baixado não tem a pasta site' }
    Get-ChildItem (Split-Path $novoSite -Parent) -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

    # para o servidor (se estiver aberto) para liberar os arquivos
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*servidor.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    Start-Sleep -Milliseconds 600

    $ant = Join-Path $base 'site_anterior'
    if (Test-Path $ant) { Remove-Item $ant -Recurse -Force }
    Move-Item $site $ant
    Copy-Item $novoSite -Destination $site -Recurse   # copiar (e não mover): o TEMP pode estar em outro disco
    # o programa (abrir/atualizar) também vem atualizado; este script já está na memória, então pode ser trocado
    $novoBase = Split-Path $novoSite -Parent
    Copy-Item (Join-Path $novoBase 'programa\*') -Destination (Join-Path $base 'programa') -Recurse -Force
    Get-ChildItem $novoBase -Filter '*.vbs' | Copy-Item -Destination $base -Force
    & $aviso "Atualizado da versão $atual para a $nova.`nA versão anterior ficou guardada na pasta site_anterior." 'Information'
    Start-Process 'wscript.exe' -ArgumentList ('"' + (Join-Path $base 'Abrir Imoveis 3D.vbs') + '"')
} catch {
    if (-not (Test-Path $site) -and (Test-Path (Join-Path $base 'site_anterior'))) { Move-Item (Join-Path $base 'site_anterior') $site }
    & $aviso "Não deu para atualizar: $($_.Exception.Message)`nNada foi perdido, a versão $atual continua aqui." 'Error'
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
