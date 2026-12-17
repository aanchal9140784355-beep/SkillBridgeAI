# SkillBridge AI - backend setup
# 1) stores your settings from .env as private "user secrets"
# 2) creates the database tables (EF Core migrations)
# Run it with:  2-setup-backend.bat   (double-click)

$ErrorActionPreference = 'Continue'

$root         = Split-Path -Parent $PSScriptRoot
$envFile      = Join-Path $root '.env'
$apiProject   = Join-Path $root 'backend\SkillBridge.Api'
$infraProject = Join-Path $root 'backend\SkillBridge.Infrastructure'

function Fail($message) {
    Write-Host ""
    Write-Host "ERROR: $message" -ForegroundColor Red
    exit 1
}

function Read-DotEnv($path) {
    $map = @{}
    foreach ($raw in Get-Content $path) {
        $line = $raw.Trim()
        if ($line.Length -eq 0 -or $line.StartsWith('#') -or -not $line.Contains('=')) { continue }
        $idx = $line.IndexOf('=')
        $map[$line.Substring(0, $idx).Trim()] = $line.Substring($idx + 1).Trim().Trim('"')
    }
    return $map
}

# ---- 0. checks ----
if (-not (Test-Path $envFile)) {
    Fail "The file .env was not found. Copy .env.example to .env, change the passwords, then run this again."
}
dotnet --version | Out-Null
if ($LASTEXITCODE -ne 0) { Fail ".NET SDK is not installed. Install the .NET 10 SDK first." }

$cfg = Read-DotEnv $envFile
foreach ($required in @('MSSQL_SA_PASSWORD', 'DB_SERVER', 'DB_NAME', 'DB_USER', 'SEED_ADMIN_EMAIL', 'SEED_ADMIN_PASSWORD')) {
    if (-not $cfg.ContainsKey($required) -or [string]::IsNullOrWhiteSpace($cfg[$required])) {
        Fail "$required is missing in .env"
    }
}

# ---- 1. JWT key (generated once, saved back to .env) ----
if (-not $cfg.ContainsKey('JWT_KEY') -or [string]::IsNullOrWhiteSpace($cfg['JWT_KEY'])) {
    Write-Host "Generating a random JWT signing key..."
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $cfg['JWT_KEY'] = [Convert]::ToBase64String($bytes)

    $lines = Get-Content $envFile | ForEach-Object {
        if ($_ -match '^JWT_KEY=') { 'JWT_KEY=' + $cfg['JWT_KEY'] } else { $_ }
    }
    Set-Content -Path $envFile -Value $lines
}

# ---- 2. store secrets ----
function Set-Secret($name, $value) {
    if ([string]::IsNullOrWhiteSpace($value)) { return }
    dotnet user-secrets set $name $value --project $apiProject | Out-Null
    if ($LASTEXITCODE -ne 0) { Fail "Could not store secret $name" }
}

$conn = $cfg['DB_CONNECTION_STRING']
if ([string]::IsNullOrWhiteSpace($conn)) {
    $conn = "Server=$($cfg['DB_SERVER']);Database=$($cfg['DB_NAME']);User Id=$($cfg['DB_USER']);Password=$($cfg['MSSQL_SA_PASSWORD']);TrustServerCertificate=True"
}

Write-Host "Storing settings as user secrets..."
Set-Secret 'ConnectionStrings:DefaultConnection' $conn
Set-Secret 'Jwt:Key' $cfg['JWT_KEY']
Set-Secret 'Seed:AdminEmail' $cfg['SEED_ADMIN_EMAIL']
Set-Secret 'Seed:AdminPassword' $cfg['SEED_ADMIN_PASSWORD']
Set-Secret 'Ai:Provider' $cfg['AI_PROVIDER']
Set-Secret 'Ai:GeminiApiKey' $cfg['GEMINI_API_KEY']
Set-Secret 'Ai:OpenAiApiKey' $cfg['OPENAI_API_KEY']
Set-Secret 'Ai:GeminiModel' $cfg['AI_GEMINI_MODEL']
Set-Secret 'Ai:OpenAiModel' $cfg['AI_OPENAI_MODEL']

# ---- 3. EF Core tool ----
dotnet ef --version 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Installing the EF Core command-line tool (dotnet-ef 10.x)..."
    dotnet tool install --global dotnet-ef --version "10.*"
    if ($LASTEXITCODE -ne 0) { Fail "Could not install dotnet-ef." }
}

# ---- 4. database ----
# The EF tool must run in Development mode so that it can read the user secrets.
$env:ASPNETCORE_ENVIRONMENT = 'Development'

$migrationsDir = Join-Path $infraProject 'Data\Migrations'
if (-not (Test-Path $migrationsDir)) {
    # Brand-new setup: one migration that contains every table in the model.
    Write-Host "Creating the first migration (InitialCreate)..."
    dotnet ef migrations add InitialCreate --project $infraProject --startup-project $apiProject --output-dir Data/Migrations
    if ($LASTEXITCODE -ne 0) { Fail "Creating the migration failed. Scroll up to read the first error." }
}
else {
    # Existing setup: add a migration for each feature whose tables/columns are not in the migrations yet.
    #   AddResumes           = Phase 4 tables  (Resumes, ExtractedSkills)
    #   AddResumeScoreAndGap = Phase 5 columns (score, target role, skill gap, evidence)
    #   AddLearningRoadmap   = Phase 6 tables  (LearningRoadmaps, RoadmapSkills, RoadmapTasks)
    $steps = @(
        @{ Name = 'AddResumes';           Pattern = 'Resumes' },
        @{ Name = 'AddResumeScoreAndGap'; Pattern = 'ResumeScore' },
        @{ Name = 'AddLearningRoadmap';   Pattern = 'LearningRoadmaps' }
    )
    foreach ($step in $steps) {
        $found = Select-String -Path (Join-Path $migrationsDir '*.cs') -Pattern $step.Pattern -Quiet
        if (-not $found) {
            Write-Host "Creating migration $($step.Name)..."
            dotnet ef migrations add $step.Name --project $infraProject --startup-project $apiProject --output-dir Data/Migrations
            if ($LASTEXITCODE -ne 0) { Fail "Creating the $($step.Name) migration failed. Scroll up to read the first error." }
        }
    }
}

$ok = $false
for ($attempt = 1; $attempt -le 6; $attempt++) {
    Write-Host "Creating/updating the database (attempt $attempt of 6)..."
    dotnet ef database update --project $infraProject --startup-project $apiProject
    if ($LASTEXITCODE -eq 0) { $ok = $true; break }
    Write-Host "SQL Server may still be starting. Waiting 10 seconds..." -ForegroundColor Yellow
    Start-Sleep -Seconds 10
}
if (-not $ok) { Fail "Could not create the database. Is SQL Server running (step 1) and is the password in .env correct?" }

Write-Host ""
Write-Host "Backend setup finished." -ForegroundColor Green
Write-Host "Next: double-click 3-run-backend.bat"
