@echo off
cd /d "%~dp0"
if not exist ".env" (
  echo The file .env does not exist yet.
  echo Copy .env.example to .env, change the passwords, then run this again.
  pause
  exit /b 1
)
docker compose up -d
echo.
echo SQL Server is starting. Give it about 30 seconds before step 2.
pause
