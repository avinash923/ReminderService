$ErrorActionPreference = 'Stop'
$projectPath = Split-Path -Parent $PSScriptRoot
$privateEnvPath = Join-Path $projectPath '.env'
if (-not (Test-Path -LiteralPath $privateEnvPath)) { throw 'Initialize the private .env first.' }
Push-Location -LiteralPath $projectPath
try {
    & docker compose up -d --wait --wait-timeout 180
    if ($LASTEXITCODE -ne 0) { throw 'Local application startup failed.' }
    & docker compose -f docker-compose.yml -f docker-compose.share.yml up -d --no-deps share
    if ($LASTEXITCODE -ne 0) { throw 'Temporary tunnel startup failed.' }
    $sharedUrl = $null
    for ($checkIndex = 0; $checkIndex -lt 30; $checkIndex++) {
        $tunnelOutput = (& docker compose -f docker-compose.yml -f docker-compose.share.yml logs --no-color --tail 100 share 2>&1 | Out-String)
        $urlMatch = [regex]::Match($tunnelOutput, 'https://[a-z0-9-]+\.trycloudflare\.com')
        if ($urlMatch.Success) { $sharedUrl = $urlMatch.Value; break }
        Start-Sleep -Seconds 2
    }
    if (-not $sharedUrl) { throw 'No tunnel URL was returned. Inspect the share container logs.' }
    if (Test-Path Env:CORS_ORIGINS) { throw 'Remove the CORS_ORIGINS shell override and rerun so the saved origin can take effect.' }
    $privateEnvText = [IO.File]::ReadAllText($privateEnvPath)
    $originMatch = [regex]::Match($privateEnvText, '(?m)^CORS_ORIGINS=(.*)$')
    $origins = @('http://localhost:8088', 'http://127.0.0.1:8088')
    if ($originMatch.Success) { $origins += $originMatch.Groups[1].Value.Trim().Split(',') }
    $origins = @($origins | Where-Object { $_ -and $_ -notmatch '^https://[a-z0-9-]+\.trycloudflare\.com$' } | Select-Object -Unique)
    $origins += $sharedUrl
    $newOriginLine = 'CORS_ORIGINS=' + ($origins -join ',')
    if ($originMatch.Success) { $privateEnvText = [regex]::Replace($privateEnvText, '(?m)^CORS_ORIGINS=.*$', $newOriginLine) }
    else { $privateEnvText = $privateEnvText.TrimEnd() + "`r`n" + $newOriginLine + "`r`n" }
    [IO.File]::WriteAllText($privateEnvPath, $privateEnvText, [Text.UTF8Encoding]::new($false))
    $privateEnvText = $null
    & docker compose up -d --no-deps --wait --wait-timeout 180 backend
    if ($LASTEXITCODE -ne 0) { throw 'Backend configuration update failed.' }
    $localDataPath = Join-Path $projectPath '.local-data'
    $null = New-Item -ItemType Directory -Path $localDataPath -Force
    [IO.File]::WriteAllText((Join-Path $localDataPath 'shared-url.txt'), $sharedUrl)
    Write-Host ('Shared preview: ' + $sharedUrl)
    Write-Host 'Your friend should register on this URL, then create a reminder to their own recipient address.'
    Write-Host 'Keep this computer, Docker and the share container running. This is a temporary testing URL.'
    Write-Host 'Stop only the public preview with: docker compose -f docker-compose.yml -f docker-compose.share.yml stop share'
} finally { Pop-Location }
