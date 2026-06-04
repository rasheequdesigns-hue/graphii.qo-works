$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://localhost:8081/')
$listener.Start()
Write-Host 'Server running at http://localhost:8081/'

while ($listener.IsListening) {
    $context = $listener.GetContext()
    $request = $context.Request
    $response = $context.Response

    $response.Headers.Add('Cache-Control', 'no-cache, no-store, must-revalidate')
    $response.Headers.Add('Pragma', 'no-cache')
    $response.Headers.Add('Expires', '0')

    $localPath = $request.Url.LocalPath.TrimStart('/')
    if ($localPath -eq '') { $localPath = 'index.html' }
    $filePath = Join-Path 'c:\Users\rashe\Downloads\html' $localPath

    if (Test-Path $filePath) {
        $content = [System.IO.File]::ReadAllBytes($filePath)
        $response.ContentType = 'text/html; charset=utf-8'
        $response.ContentLength64 = $content.Length
        $response.OutputStream.Write($content, 0, $content.Length)
    } else {
        $response.StatusCode = 404
        $buffer = [System.Text.Encoding]::UTF8.GetBytes('Not Found')
        $response.OutputStream.Write($buffer, 0, $buffer.Length)
    }
    $response.Close()
}
