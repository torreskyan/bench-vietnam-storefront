param(
    [switch]$Apply
)

$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$htmlPath = Join-Path $projectRoot "index.html"
$imageDirectory = Join-Path $projectRoot "assets\images\products"

if (-not (Test-Path $htmlPath)) {
    throw "Could not find index.html in $projectRoot"
}

$utf8WithoutBom = New-Object System.Text.UTF8Encoding($false)
$html = [System.IO.File]::ReadAllText($htmlPath, [System.Text.Encoding]::UTF8)
$pattern = 'https://shop\.bench\.com\.ph/cdn/shop/files/[^\s""''<>]+'
$urls = [regex]::Matches($html, $pattern) |
    ForEach-Object { $_.Value } |
    Where-Object { $_ } |
    Sort-Object -Unique

if ($urls.Count -eq 0) {
    Write-Host "No shop.bench.com.ph product photo URLs were found."
    exit 0
}

Write-Host "Found $($urls.Count) unique product photo URLs."

if (-not $Apply) {
    Write-Host "Dry run only. Re-run with -Apply to download and update index.html."
    $urls | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" }
    exit 0
}

New-Item -ItemType Directory -Force -Path $imageDirectory | Out-Null

$downloadedUrls = @{}
$backupSuffix = (Get-Date).ToString("yyyyMMdd-HHmmss")
$backupPath = "$htmlPath.backup-$backupSuffix"
Copy-Item -Path $htmlPath -Destination $backupPath

foreach ($url in $urls) {
    try {
        $uri = [Uri]$url
        $fileName = [Uri]::UnescapeDataString([System.IO.Path]::GetFileName($uri.AbsolutePath))
        $fileName = [regex]::Replace($fileName, '[<>:"/\\|?*]', '_')

        if (-not $fileName) {
            throw "Could not determine a file name"
        }

        $destination = Join-Path $imageDirectory $fileName
        Invoke-WebRequest -Uri $url -OutFile $destination -UseBasicParsing

        $localUrl = "/assets/images/products/$fileName"
        $html = $html.Replace($url, $localUrl)
        $downloadedUrls[$url] = $localUrl
        Write-Host "Downloaded $fileName"
    }
    catch {
        Write-Warning "Could not download $url"
        Write-Warning $_.Exception.Message
    }
}

[System.IO.File]::WriteAllText($htmlPath, $html, $utf8WithoutBom)

Write-Host ""
Write-Host "Downloaded $($downloadedUrls.Count) of $($urls.Count) photos."
Write-Host "Updated $htmlPath"
Write-Host "Backup saved as $backupPath"
