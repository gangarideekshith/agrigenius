# Stops AgriGenius: closes the website, backend and ML service windows and stops the database.
# Your data is KEPT (the database is stopped, never deleted).
# Double-click "Stop AgriGenius.bat", or run:  scripts\windows\stop.ps1
# Add -KeepDatabase to leave the database running.

param([switch]$KeepDatabase)

. "$PSScriptRoot\common.ps1"

Write-Host ''
Write-Host '  AgriGenius - stopping the app (your data is kept)' -ForegroundColor Green

Write-Step 'Closing the AgriGenius windows'
$windows = Read-Windows
foreach ($key in @('frontend', 'backend', 'ml')) {
    $part = $Parts[$key]
    $windowPid = $windows[$key]
    if ($windowPid -and (Get-Process -Id $windowPid -ErrorAction SilentlyContinue)) {
        & taskkill.exe /PID $windowPid /T /F *> $null
        Write-Ok "$($part.Name) window closed"
    }
}
Remove-Item -LiteralPath $WindowFile -ErrorAction SilentlyContinue

# Anything still listening on the app's ports (for example started by hand in a terminal).
# Only java, node and python are stopped; other programs are reported, never killed.
Write-Step 'Checking the app ports'
foreach ($key in @('frontend', 'backend', 'ml')) {
    $part = $Parts[$key]
    $conns = Get-NetTCPConnection -LocalPort $part.Port -State Listen -ErrorAction SilentlyContinue
    if (-not $conns) { Write-Ok "$($part.Name) is stopped (port $($part.Port) free)"; continue }
    foreach ($procId in ($conns | Select-Object -ExpandProperty OwningProcess -Unique)) {
        $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
        if (-not $proc) { continue }
        if (@('java', 'node', 'python', 'pythonw') -contains $proc.ProcessName) {
            Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
            Write-Ok "$($part.Name) stopped ($($proc.ProcessName), process $procId)"
        } else {
            Write-Warn2 "Port $($part.Port) is used by another program ($($proc.ProcessName), process $procId). It was left alone."
        }
    }
}

if ($KeepDatabase) {
    Write-Step 'Database left running (-KeepDatabase)'
} elseif (Test-DockerRunning) {
    Write-Step 'Stopping the database (data is kept)'
    if ((Get-DbHealth) -eq 'missing') {
        Write-Ok 'Database is not running'
    } else {
        & docker @Compose stop 2>&1 | ForEach-Object { Write-Info $_ }
        Write-Ok 'Database stopped'
    }
} else {
    Write-Step 'Docker Desktop is not running, so the database is already stopped'
}

Write-Host ''
Write-Host '  AgriGenius is stopped. You can quit Docker Desktop from the taskbar if you like.' -ForegroundColor Green
Write-Host ''
