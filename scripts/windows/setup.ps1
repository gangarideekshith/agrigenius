# First-time setup for AgriGenius on Windows. Safe to run again: finished steps are skipped.
# Double-click "Setup AgriGenius (first time).bat", or run:  scripts\windows\setup.ps1
# It checks the tools, creates the settings files with random secrets (never shown), installs
# the ML service and website packages, trains the crop model, starts the database and loads
# the chatbot's farming knowledge. Add -Reinstall to reinstall the website packages.

param([switch]$Reinstall)

. "$PSScriptRoot\common.ps1"

function New-Secret {
    $bytes = New-Object byte[] 48
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return [Convert]::ToBase64String($bytes)
}

function Write-TextNoBom([string]$path, [string]$text) {
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))
}

# Sets KEY=value in a .env text (adds the line if missing). Returns the new text.
function Set-EnvLine([string]$text, [string]$key, [string]$value) {
    $pattern = "(?m)^$([regex]::Escape($key))=.*$"
    if ($text -match $pattern) { return [regex]::Replace($text, $pattern, { param($m) "$key=$value" }) }
    return $text.TrimEnd() + "`n$key=$value`n"
}

Write-Host ''
Write-Host '  AgriGenius - first-time setup' -ForegroundColor Green
Write-Host '  This can take 10-20 minutes the first time (downloads). Leave this window open.' -ForegroundColor Green

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 1 of 6: checking the tools you need'
$java = Use-Java21
if ($java) { Write-Ok "Java 21 ($java)" } else { Stop-WithMessage 'Java 21 is missing. Install "Temurin JDK 21" from https://adoptium.net/temurin/releases/?version=21 (Windows x64 .msi; tick "Set JAVA_HOME"), then run Setup again.' }
Use-JavaTempFix

if (-not (Test-CommandExists 'node')) { Stop-WithMessage 'Node.js is missing. Install the LTS version from https://nodejs.org (Windows Installer .msi), then run Setup again.' }
$nodeMajor = [int](((& node -v) -replace '^v', '') -split '\.')[0]
if ($nodeMajor -lt 22) { Stop-WithMessage "Node.js $(& node -v) is too old. Install the current LTS from https://nodejs.org, then run Setup again." }
Write-Ok "Node.js $(& node -v)"

$python = $null
if (Test-CommandExists 'py') {
    & py -3.12 -c "import sys" *> $null
    if ($LASTEXITCODE -eq 0) { $python = @('py', '-3.12') }
}
if (-not $python -and (Test-CommandExists 'python')) {
    $ver = (& python -c "import sys; print('%d.%d' % sys.version_info[:2])" 2>$null | Out-String).Trim()
    if ($ver -match '^3\.(1[2-9])$') { $python = @('python') }
}
$venvPython = Join-Path $RepoRoot 'ml-service\.venv\Scripts\python.exe'
if (-not $python -and -not (Test-Path $venvPython)) { Stop-WithMessage 'Python 3.12 is missing. Install Python 3.12 from https://www.python.org/downloads/windows/ (tick "Add python.exe to PATH"), then run Setup again.' }
if ($python) { Write-Ok "Python ($($python -join ' '))" } else { Write-Ok 'Python environment already exists' }

if (-not (Test-CommandExists 'docker')) { Stop-WithMessage 'Docker Desktop is missing. Install it from https://www.docker.com/products/docker-desktop/ , start it once, then run Setup again.' }
Write-Ok 'Docker Desktop is installed'

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 2 of 6: settings files (.env)'
$envFile = Join-Path $RepoRoot '.env'
if (-not (Test-Path $envFile)) {
    $text = Get-Content -LiteralPath (Join-Path $RepoRoot '.env.example') -Raw -Encoding UTF8
    foreach ($key in @('POSTGRES_PASSWORD', 'DB_PASSWORD', 'JWT_SECRET', 'ML_SERVICE_API_KEY')) {
        $text = Set-EnvLine $text $key (New-Secret)
    }
    # Turn on the chatbot's knowledge search (local, free).
    $text = Set-EnvLine $text 'EMBEDDING_PROVIDER' 'e5-onnx'
    $text = Set-EnvLine $text 'VECTOR_STORE_TYPE' 'pgvector'
    # An empty "KEY=" would override the app's built-in default with an empty value; comment those out.
    $text = [regex]::Replace($text, '(?m)^([A-Z0-9_]+)=[ \t]*\r?$', '# $1=')
    Write-TextNoBom $envFile $text
    Write-Ok 'Created .env with new random passwords and keys (they are not shown)'
} else {
    $values = Read-DotEnv $envFile
    $problems = @()
    foreach ($name in @('POSTGRES_DB', 'POSTGRES_USER', 'POSTGRES_PASSWORD', 'DB_USERNAME', 'DB_PASSWORD', 'JWT_SECRET', 'ML_SERVICE_API_KEY')) {
        $v = $values[$name]
        if (-not $v -or $v -match 'CHANGE_ME|REPLACE_WITH') { $problems += $name }
    }
    if ($problems.Count -gt 0) { Stop-WithMessage ".env exists but these settings are missing or still placeholders: $($problems -join ', '). Fill them in (see docs\RUN_GUIDE.md part 3), or rename .env to .env.old and run Setup again to create a new one." }
    Write-Ok '.env already exists and has the required settings (kept as it is)'
}
$rootValues = Read-DotEnv $envFile

$mlEnv = Join-Path $RepoRoot 'ml-service\.env'
$sharedKey = $rootValues['ML_SERVICE_API_KEY']
if (-not (Test-Path $mlEnv)) {
    $text = Get-Content -LiteralPath (Join-Path $RepoRoot 'ml-service\.env.example') -Raw -Encoding UTF8
    $text = Set-EnvLine $text 'ML_INTERNAL_API_KEY' $sharedKey
    Write-TextNoBom $mlEnv $text
    Write-Ok 'Created ml-service\.env with the same shared key as the backend'
} else {
    $mlValues = Read-DotEnv $mlEnv
    if ($mlValues['ML_INTERNAL_API_KEY'] -ne $sharedKey) {
        $text = Get-Content -LiteralPath $mlEnv -Raw -Encoding UTF8
        Copy-Item -LiteralPath $mlEnv -Destination "$mlEnv.bak" -Force
        Write-TextNoBom $mlEnv (Set-EnvLine $text 'ML_INTERNAL_API_KEY' $sharedKey)
        Write-Ok 'ml-service\.env key did not match the backend key; fixed it (old file saved as ml-service\.env.bak)'
    } else {
        Write-Ok 'ml-service\.env already exists with the matching key'
    }
}

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 3 of 6: ML service (Python packages and crop model)'
$mlDir = Join-Path $RepoRoot 'ml-service'
if (-not (Test-Path $venvPython)) {
    Write-Info 'Creating the Python environment...'
    $exe = $python[0]; $pyArgs = @(); if ($python.Count -gt 1) { $pyArgs = $python[1..($python.Count - 1)] }
    & $exe @pyArgs -m venv (Join-Path $mlDir '.venv')
    if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Could not create the Python environment (ml-service\.venv).' }
}
Write-Info 'Installing Python packages (quick if already installed)...'
& $venvPython -m pip install --disable-pip-version-check -q -r (Join-Path $mlDir 'requirements.txt')
if ($LASTEXITCODE -ne 0) { Stop-WithMessage 'Installing the Python packages failed. Check your internet connection and run Setup again.' }
Write-Ok 'Python packages installed'

$modelDir = Join-Path $mlDir 'models\crop_recommendation\1.0.0'
if (Test-Path (Join-Path $modelDir 'model.joblib')) {
    Write-Ok 'Crop model is already trained'
} else {
    Write-Info 'Training the crop model (about 20 seconds)...'
    Push-Location $mlDir
    & $venvPython -m training.train_crop_model --csv data/raw/Crop_recommendation.csv --out models/crop_recommendation --version 1.0.0 --data-label DEMO_PUBLIC_DATASET --seed 42
    $code = $LASTEXITCODE
    Pop-Location
    if ($code -ne 0) { Stop-WithMessage 'Training the crop model failed (see the messages above).' }
    Write-Ok 'Crop model trained'
}

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 4 of 6: website packages'
$feDir = Join-Path $RepoRoot 'frontend'
if ($Reinstall -or -not (Test-Path (Join-Path $feDir 'node_modules'))) {
    Write-Info 'Installing website packages (a few minutes the first time)...'
    Push-Location $feDir
    $env:NG_CLI_ANALYTICS = 'false'
    & npm.cmd ci --no-audit --no-fund
    $code = $LASTEXITCODE
    Pop-Location
    if ($code -ne 0) { Stop-WithMessage 'Installing the website packages failed. Check your internet connection and run Setup again.' }
    Write-Ok 'Website packages installed'
} else {
    Write-Ok 'Website packages already installed (run Setup with -Reinstall after pulling new code)'
}

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 5 of 6: database'
Start-DockerIfNeeded
Start-Database

# ---------------------------------------------------------------------------------------------
Write-Step 'Step 6 of 6: chatbot farming knowledge'
if ($rootValues['EMBEDDING_PROVIDER'] -ne 'e5-onnx' -or $rootValues['VECTOR_STORE_TYPE'] -ne 'pgvector') {
    Write-Warn2 'Skipped: knowledge search is off in .env (needs EMBEDDING_PROVIDER=e5-onnx and VECTOR_STORE_TYPE=pgvector).'
} else {
    $docs = Invoke-DbScalar "select count(*) from knowledge_documents where status = 'ACTIVE'"
    if ($docs -and [int]$docs -gt 0) {
        Write-Ok "Already loaded ($docs documents)"
    } else {
        Write-Info 'Loading the farming articles (first time: also downloads the search model, about 5-10 minutes)...'
        Push-Location (Join-Path $RepoRoot 'backend')
        & .\mvnw.cmd -q spring-boot:run "-Dspring-boot.run.profiles=local,ingest"
        $code = $LASTEXITCODE
        Pop-Location
        if ($code -ne 0) { Stop-WithMessage 'Loading the farming knowledge failed (see the messages above).' }
        $docs = Invoke-DbScalar "select count(*) from knowledge_documents where status = 'ACTIVE'"
        Write-Ok "Loaded $docs documents"
    }
}

Write-Host ''
Write-Host '  Setup is complete.' -ForegroundColor Green
Write-Host '  Next: double-click "Start AgriGenius.bat" to run the app.'
Write-Host '  Optional: turn on the free chat assistant (docs\RUN_GUIDE.md part 5).'
Write-Host ''
