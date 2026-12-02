# Make a source-only archive for a shared server. Never copy the private .env.
$ErrorActionPreference = 'Stop'
$projectPath = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $projectPath
try {
    $sourcePaths = @(& git ls-files --cached --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'Git could not list deployment source files.' }
    $allowedRootFiles = @('README.md', '.gitignore', '.gitattributes', '.dockerignore', '.env.example', 'docker-compose.yml', 'docker-compose.production.yml', 'docker-compose.share.yml')
    $sourcePaths = @($sourcePaths | Where-Object {
        ($allowedRootFiles -contains $_ -or $_ -match '^(backend|frontend|database|docker|documentation|tools|\.github)/') -and
        $_ -notmatch '(^|/)(node_modules|target|dist|\.git|\.local-data|\.local-secrets|backups)(/|$)' -and
        $_ -notmatch '\.(log|eml|private\.json)$' -and
        ($_ -notmatch '(^|/)\.env($|\.)' -or $_ -eq '.env.example')
    })
    if ($sourcePaths.Count -lt 10) { throw 'The source list is unexpectedly small; no archive created.' }
    $bundleDirectory = Join-Path $projectPath '.local-data/deployment'
    $null = New-Item -ItemType Directory -Path $bundleDirectory -Force
    $stagePath = Join-Path $bundleDirectory ('source-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $stagePath
    foreach ($relativePath in $sourcePaths) {
        $destinationPath = Join-Path $stagePath $relativePath
        $null = New-Item -ItemType Directory -Path (Split-Path -Parent $destinationPath) -Force
        Copy-Item -LiteralPath (Join-Path $projectPath $relativePath) -Destination $destinationPath
    }
    $archivePath = Join-Path $bundleDirectory ('SmartReminder-deploy-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
    # .NET preserves dotfiles required for Docker and Maven on Windows.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($stagePath, $archivePath)
    $zip = [IO.Compression.ZipFile]::OpenRead($archivePath)
    try {
        $forbiddenEntries = @($zip.Entries | Where-Object {
            $_.FullName -match '(^|[/\\])\.env($|\.)' -and $_.FullName -ne '.env.example'
        })
        if ($forbiddenEntries.Count -ne 0) { throw 'Archive verification found a forbidden environment file. Do not upload it.' }
        Write-Host ('Verified source files: ' + $zip.Entries.Count)
        Write-Host 'Private .env, Git metadata, dependencies, database files and captured mail are excluded.'
    } finally { $zip.Dispose() }
    Write-Host ('Deployment archive: ' + $archivePath)
} finally { Pop-Location }
