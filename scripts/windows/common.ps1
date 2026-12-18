# Shared helpers for the AgriGenius Windows scripts (setup, start, stop, status).
# Dot-source it:  . "$PSScriptRoot\common.ps1"
# Works in Windows PowerShell 5.1 and PowerShell 7. Never prints secret values.

# 'Continue': Windows PowerShell 5.1 turns a native program's error output into exceptions under 'Stop';
# every step below checks its own result instead.
$ErrorActionPreference = 'Continue'
$RepoRoot   = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$RunDir     = Join-Path $RepoRoot '.run'
$WindowFile = Join-Path $RunDir 'windows.json'
$Compose    = @('compose', '--env-file', (Join-Path $RepoRoot '.env'), '-f', (Join-Path $RepoRoot 'infra\docker-compose.yml'))
$DbContainer = 'agrigenius-postgres'

$Parts = [ordered]@{
    ml       = @{ Name = 'ML service';  Port = 8001; Url = 'http://127.0.0.1:8001/health/ready'; Dir = 'ml-service' }
    backend  = @{ Name = 'Backend';     Port = 8080; Url = 'http://localhost:8080/actuator/health'; Dir = 'backend' }
    frontend = @{ Name = 'Website';     Port = 4200; Url = 'http://localhost:4200/'; Dir = 'frontend' }
}

function Write-Step([string]$text)  { Write-Host ''; Write-Host "==> $text" -ForegroundColor Cyan }
function Write-Ok([string]$text)    { Write-Host "    [OK]   $text" -ForegroundColor Green }
function Write-Warn2([string]$text) { Write-Host "    [!]    $text" -ForegroundColor Yellow }
function Write-Bad([string]$text)   { Write-Host "    [X]    $text" -ForegroundColor Red }
function Write-Info([string]$text)  { Write-Host "           $text" }

function Stop-WithMessage([string]$text) {
    Write-Bad $text
    Write-Host ''
    Write-Host 'Fix the problem above, then run this again. See docs\RUN_GUIDE.md, section "Troubleshooting".' -ForegroundColor Yellow
    exit 1
}

# Reads KEY=VALUE lines of a .env file into a hashtable (comments and blank lines skipped).
function Read-DotEnv([string]$path) {
    $values = @{}
    if (-not (Test-Path $path)) { return $values }
    foreach ($line in Get-Content -LiteralPath $path -Encoding UTF8) {
        if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
        $key, $value = $line -split '=', 2
        $values[$key.Trim()] = $value.Trim()
    }
    return $values
}

function Test-CommandExists([string]$name) {
    return [bool](Get-Command $name -ErrorAction SilentlyContinue)
}

function Test-PortListening([int]$port) {
    $conn = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
    return [bool]$conn
}

# Returns the HTTP status code (0 when nothing answers).
function Get-HttpStatus([string]$url, [int]$timeoutSec = 5) {
    try {
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $timeoutSec
        return [int]$r.StatusCode
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    } catch {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}

# Finds JDK 21 and sets JAVA_HOME for this window and the windows it opens (no global change).
function Use-Java21 {
    $candidates = @()
    if ($env:JAVA_HOME) { $candidates += $env:JAVA_HOME }
    foreach ($base in @("$env:ProgramFiles\Java", "$env:ProgramFiles\Eclipse Adoptium", "$env:ProgramFiles\Microsoft", "$env:ProgramFiles\Amazon Corretto", "$env:ProgramFiles\Zulu")) {
        if (Test-Path $base) {
            $candidates += (Get-ChildItem $base -Directory -Filter 'jdk-21*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | ForEach-Object { $_.FullName })
            $candidates += (Get-ChildItem $base -Directory -Filter 'zulu21*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        }
    }
    foreach ($jdkHome in $candidates) {
        $java = Join-Path $jdkHome 'bin\java.exe'
        $release = Join-Path $jdkHome 'release'
        if (-not (Test-Path $java) -or -not (Test-Path $release)) { continue }
        # The JDK's "release" file holds e.g. JAVA_VERSION="21.0.12".
        if ((Get-Content -LiteralPath $release -Raw) -match 'JAVA_VERSION="21[\."]') {
            $env:JAVA_HOME = $jdkHome
            $env:Path = (Join-Path $jdkHome 'bin') + ';' + $env:Path
            return $jdkHome
        }
    }
    return $null
}

# Java on some Windows PCs cannot create its internal socket files under AppData; a short folder fixes it.
function Use-JavaTempFix {
    if ($env:JDK_JAVA_OPTIONS -and $env:JDK_JAVA_OPTIONS -match 'unixdomain.tmpdir') { return }
    $dir = Join-Path $RunDir 'jtmp'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $env:JDK_JAVA_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$dir"
}

function Test-DockerRunning {
    if (-not (Test-CommandExists 'docker')) { return $false }
    & docker info *> $null
    return ($LASTEXITCODE -eq 0)
}

# Starts Docker Desktop if it is installed but not running, and waits up to 3 minutes.
function Start-DockerIfNeeded {
    if (Test-DockerRunning) { Write-Ok 'Docker Desktop is running'; return }
    if (-not (Test-CommandExists 'docker')) {
        Stop-WithMessage 'Docker Desktop is not installed. Install it from https://www.docker.com/products/docker-desktop/ and run this again.'
    }
    $exe = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
    if (-not (Test-Path $exe)) { Stop-WithMessage 'Docker is installed but not running. Open Docker Desktop from the Start menu, wait for "Engine running", then run this again.' }
    Write-Info 'Starting Docker Desktop (this can take a minute)...'
    Start-Process $exe
    $deadline = (Get-Date).AddMinutes(3)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 5
        if (Test-DockerRunning) { Write-Ok 'Docker Desktop is running'; return }
    }
    Stop-WithMessage 'Docker Desktop did not finish starting in 3 minutes. Open it, wait for "Engine running", then run this again.'
}

function Get-DbHealth {
    $status = & docker inspect -f '{{if not .State.Running}}stopped{{else if .State.Health}}{{.State.Health.Status}}{{else}}running{{end}}' $DbContainer 2>$null
    if ($LASTEXITCODE -ne 0) { return 'missing' }
    return ($status | Out-String).Trim()
}

# Starts the database container (keeps all data) and waits until it is healthy.
function Start-Database {
    if (-not (Test-Path (Join-Path $RepoRoot '.env'))) { Stop-WithMessage 'The settings file .env is missing. Run "Setup AgriGenius (first time).bat" first.' }
    if ((Get-DbHealth) -eq 'healthy') { Write-Ok 'Database is already running'; return }
    Write-Info 'Starting the database...'
    & docker @Compose up -d 2>&1 | ForEach-Object { Write-Info $_ }
    if ($LASTEXITCODE -ne 0) {
        Write-Info 'First try failed (often a port that is still closing). Trying again in 10 seconds...'
        Start-Sleep -Seconds 10
        & docker @Compose up -d 2>&1 | ForEach-Object { Write-Info $_ }
        if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'The database container could not start. See "Database will not start" in the troubleshooting guide.' }
    }
    $deadline = (Get-Date).AddMinutes(2)
    while ((Get-Date) -lt $deadline) {
        if ((Get-DbHealth) -eq 'healthy') { Write-Ok 'Database is running (port 5432)'; return }
        Start-Sleep -Seconds 3
    }
    Stop-WithMessage "The database did not become healthy within 2 minutes. Check it with:  docker logs $DbContainer"
}

# Runs one SQL query inside the database container using the container's own login.
function Invoke-DbScalar([string]$sql) {
    # The SQL goes in on standard input, so no quotes need escaping on the command line.
    $out = $sql | & docker exec -i $DbContainer sh -c 'psql -q -U $POSTGRES_USER -d $POSTGRES_DB -At' 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return ($out | Out-String).Trim()
}

function Save-Windows($map) {
    New-Item -ItemType Directory -Force $RunDir | Out-Null
    ($map | ConvertTo-Json) | Set-Content -LiteralPath $WindowFile -Encoding UTF8
}

function Read-Windows {
    if (-not (Test-Path $WindowFile)) { return @{} }
    $obj = Get-Content -LiteralPath $WindowFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $map = @{}
    foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = [int]$p.Value }
    return $map
}

# Opens a new PowerShell window that runs $command in $workDir and stays open, so errors stay readable.
function Start-PartWindow([string]$title, [string]$workDir, [string]$command) {
    $script = "`$host.UI.RawUI.WindowTitle = 'AgriGenius - $title'; Set-Location -LiteralPath '$workDir'; " +
              "Write-Host 'AgriGenius - $title. Leave this window open while you use the app. To stop everything, double-click Stop AgriGenius.bat' -ForegroundColor Green; " +
              $command
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
    $p = Start-Process powershell.exe -ArgumentList @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded) -WorkingDirectory $workDir -PassThru
    return $p.Id
}
