# SkillBridge AI - learning-link checker
# Reads every learning resource URL from the roadmap catalog and checks that it still opens.
# Run it with 5-check-links.bat (needs an internet connection). It changes nothing.

$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root    = Split-Path -Parent $PSScriptRoot
$catalog = Join-Path $root 'backend\SkillBridge.Application\Roadmaps\LearningCatalog.cs'
if (-not (Test-Path $catalog)) { Write-Host "Catalog not found: $catalog" -ForegroundColor Red; exit 1 }

$urls = Select-String -Path $catalog -Pattern 'https://[^"\s]+' -AllMatches |
    ForEach-Object { $_.Matches.Value } | Sort-Object -Unique
Write-Host "Checking $($urls.Count) links (this takes a few minutes)..."

$headers = @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) SkillBridgeLinkCheck' }
$bad = @(); $blocked = @(); $ok = 0

foreach ($url in $urls) {
    $status = $null
    try {
        $r = Invoke-WebRequest -Uri $url -Method Get -UseBasicParsing -TimeoutSec 25 -Headers $headers -MaximumRedirection 5
        $status = [int]$r.StatusCode
    } catch {
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode } else { $status = 0 }
    }

    if ($status -ge 200 -and $status -lt 400) { $ok++ }
    elseif ($status -in 401, 403, 429, 999) { $blocked += "$status  $url" }   # site refuses scripts; usually fine in a browser
    else { $bad += "$status  $url" }
}

Write-Host ""
Write-Host "OK: $ok" -ForegroundColor Green
if ($blocked.Count -gt 0) {
    Write-Host "Blocked for scripts (open these in a browser to confirm): $($blocked.Count)" -ForegroundColor Yellow
    $blocked | ForEach-Object { Write-Host "  $_" }
}
if ($bad.Count -gt 0) {
    Write-Host "BROKEN (status 0 = could not connect): $($bad.Count)" -ForegroundColor Red
    $bad | ForEach-Object { Write-Host "  $_" }
    Write-Host "Fix the URL in LearningCatalog.cs (or send me this list)."
} else {
    Write-Host "No broken links found." -ForegroundColor Green
}
