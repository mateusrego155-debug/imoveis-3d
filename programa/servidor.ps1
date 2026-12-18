# Imóveis 3D - servidor local (não precisa instalar nada, usa o que já vem no Windows)
# Serve a pasta "site" em http://localhost:8765 e abre o navegador. Sem internet.
$ErrorActionPreference = 'Stop'
$porta = 8765
$url = "http://localhost:$porta/"
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\site')).Path

# já está rodando? então só abre o navegador
try {
    $t = New-Object System.Net.Sockets.TcpClient
    $t.Connect('127.0.0.1', $porta); $t.Close()
    Start-Process $url; exit
} catch {}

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
Start-Process $url

while ($l.IsListening) {
    $c = $l.GetContext()
    $res = $c.Response
    try {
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
