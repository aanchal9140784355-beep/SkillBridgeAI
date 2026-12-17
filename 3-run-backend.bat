@echo off
cd /d "%~dp0backend\SkillBridge.Api"
echo Starting the API on http://localhost:5080  (press Ctrl+C to stop)
dotnet run --launch-profile http
pause
