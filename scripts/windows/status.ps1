# Shows whether each part of AgriGenius is running. Changes nothing.
# Double-click "Check AgriGenius.bat", or run:  scripts\windows\status.ps1

. "$PSScriptRoot\common.ps1"

Write-Host ''
Write-Host '  AgriGenius - status check' -ForegroundColor Green

Write-Step 'Tools'
$java = Use-Java21
if ($java) { Write-Ok "Java 21: $java" } else { Write-Bad 'Java 21: not found' }
if (Test-CommandExists 'node') { Write-Ok "Node.js: $(& node -v)" } else { Write-Bad 'Node.js: not found' }
if (Test-Path (Join-Path $RepoRoot 'ml-service\.venv\Scripts\python.exe')) { Write-Ok 'Python environment for the ML service: present' } else { Write-Bad 'Python environment for the ML service: missing (run Setup)' }
if (Test-DockerRunning) { Write-Ok 'Docker Desktop: running' } elseif (Test-CommandExists 'docker') { Write-Warn2 'Docker Desktop: installed but not running' } else { Write-Bad 'Docker Desktop: not installed' }

Write-Step 'Settings (names only, values are never shown)'
$envFile = Join-Path $RepoRoot '.env'
if (Test-Path $envFile) {
    $envValues = Read-DotEnv $envFile
    foreach ($name in @('POSTGRES_PASSWORD', 'DB_PASSWORD', 'JWT_SECRET', 'ML_SERVICE_API_KEY')) {
        $v = $envValues[$name]
        if (-not $v -or $v -match 'CHANGE_ME|REPLACE_WITH') { Write-Bad "$name is missing or still a placeholder" } else { Write-Ok "$name is set" }
    }
    $chatKey = $envValues['CHAT_API_KEY']
    if (-not $chatKey) { $chatKey = $envValues['OPENAI_API_KEY'] }
    if ($envValues['CHAT_PROVIDER'] -eq 'openai' -and $chatKey) { Write-Ok "Chat assistant: on (model $($envValues['CHAT_MODEL']))" } else { Write-Warn2 'Chat assistant: off (optional; see docs\RUN_GUIDE.md part 5)' }
} else {
    Write-Bad '.env is missing (run Setup)'
}
if (Test-Path (Join-Path $RepoRoot 'ml-service\.env')) { Write-Ok 'ml-service\.env exists' } else { Write-Bad 'ml-service\.env is missing (run Setup)' }

Write-Step 'Running parts'
$health = if (Test-DockerRunning) { Get-DbHealth } else { 'docker not running' }
if ($health -eq 'healthy') {
    Write-Ok 'Database: running (port 5432)'
    $docs = Invoke-DbScalar "select count(*) from knowledge_documents where status = 'ACTIVE'"
    if ($docs -and [int]$docs -gt 0) { Write-Ok "Chatbot knowledge: $docs documents loaded" } elseif ($docs -ne $null) { Write-Warn2 'Chatbot knowledge: none loaded (run Setup, or see docs\RUN_GUIDE.md part 5)' }
} else {
    Write-Info "Database: not running ($health)"
}
foreach ($key in $Parts.Keys) {
    $part = $Parts[$key]
    $status = Get-HttpStatus $part.Url 3
    if ($status -eq 200) { Write-Ok "$($part.Name): running  ($($part.Url))" }
    elseif ($status -gt 0) { Write-Warn2 "$($part.Name): running but not ready (HTTP $status)" }
    elseif (Test-PortListening $part.Port) { Write-Warn2 "$($part.Name): something is using port $($part.Port) but does not answer yet (still starting?)" }
    else { Write-Info "$($part.Name): stopped" }
}
Write-Host ''
