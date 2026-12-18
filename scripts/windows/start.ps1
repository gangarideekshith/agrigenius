# Starts all four parts of AgriGenius and opens the website.
# Double-click "Start AgriGenius.bat" in the project folder, or run:  scripts\windows\start.ps1
# Safe to run twice: parts that are already running are left alone.

. "$PSScriptRoot\common.ps1"

Write-Host ''
Write-Host '  AgriGenius - starting the app' -ForegroundColor Green
Write-Host '  (database, ML service, backend and website)' -ForegroundColor Green

Write-Step 'Step 1 of 4: checking the tools'
$java = Use-Java21
if (-not $java) { Stop-WithMessage 'Java 21 was not found. Install "JDK 21" (see docs\RUN_GUIDE.md, part 2).' }
Write-Ok "Java 21 found ($java)"
Use-JavaTempFix
if (-not (Test-Path (Join-Path $RepoRoot 'ml-service\.venv\Scripts\python.exe'))) { Stop-WithMessage 'The ML service is not set up yet. Run "Setup AgriGenius (first time).bat" first.' }
if (-not (Test-Path (Join-Path $RepoRoot 'frontend\node_modules'))) { Stop-WithMessage 'The website is not set up yet. Run "Setup AgriGenius (first time).bat" first.' }
if (-not (Test-Path (Join-Path $RepoRoot 'ml-service\.env'))) { Stop-WithMessage 'ml-service\.env is missing. Run "Setup AgriGenius (first time).bat" first.' }
Write-Ok 'Project is set up'

Write-Step 'Step 2 of 4: database'
Start-DockerIfNeeded
Start-Database

Write-Step 'Step 3 of 4: opening a window for each part'
$windows = Read-Windows
$commands = @{
    ml       = '.\.venv\Scripts\python.exe -m app'
    backend  = '.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local"'
    frontend = "`$env:NG_CLI_ANALYTICS = 'false'; npx.cmd ng serve"
}
foreach ($key in $Parts.Keys) {
    $part = $Parts[$key]
    if (Test-PortListening $part.Port) {
        Write-Ok "$($part.Name) is already running (port $($part.Port))"
        continue
    }
    $windows[$key] = Start-PartWindow $part.Name (Join-Path $RepoRoot $part.Dir) $commands[$key]
    Write-Ok "$($part.Name) window opened"
}
Save-Windows $windows

Write-Step 'Step 4 of 4: waiting until everything answers (first start can take several minutes)'
$limits = @{ ml = 2; backend = 8; frontend = 4 }
$allOk = $true
foreach ($key in $Parts.Keys) {
    $part = $Parts[$key]
    $deadline = (Get-Date).AddMinutes($limits[$key])
    $status = 0
    Write-Host "    ... $($part.Name)" -NoNewline
    while ((Get-Date) -lt $deadline) {
        $status = Get-HttpStatus $part.Url
        if ($status -ge 200 -and $status -lt 600) { break }
        Write-Host '.' -NoNewline
        Start-Sleep -Seconds 5
    }
    Write-Host ''
    if ($status -eq 200) {
        Write-Ok "$($part.Name) is ready"
    } elseif ($status -gt 0) {
        Write-Warn2 "$($part.Name) is running but not fully ready (HTTP $status). Look at its window for the message."
        $allOk = $false
    } else {
        Write-Bad "$($part.Name) did not answer in $($limits[$key]) minutes. Look at its window (title 'AgriGenius - $($part.Name)') for the error."
        $allOk = $false
    }
}

$env1 = Read-DotEnv (Join-Path $RepoRoot '.env')
$chatKey = $env1['CHAT_API_KEY']
if (-not $chatKey) { $chatKey = $env1['OPENAI_API_KEY'] }
if (($env1['CHAT_PROVIDER'] -ne 'openai') -or (-not $chatKey)) {
    Write-Warn2 'The chat assistant is off (no chat key in .env). Everything else works. See docs\RUN_GUIDE.md part 5 to turn it on for free.'
}

Write-Host ''
if ($allOk) {
    Write-Host '  AgriGenius is running:  http://localhost:4200' -ForegroundColor Green
    Start-Process 'http://localhost:4200'
} else {
    Write-Host '  Some parts need attention (see above). The website is at http://localhost:4200' -ForegroundColor Yellow
}
Write-Host '  Keep the AgriGenius windows open while you use the app.'
Write-Host '  When you are done, double-click "Stop AgriGenius.bat".'
Write-Host ''
