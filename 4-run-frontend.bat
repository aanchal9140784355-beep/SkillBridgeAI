@echo off
cd /d "%~dp0frontend\skillbridge-web"
echo Checking frontend packages (the first time takes a few minutes)...
call npm install
echo Starting the website on http://localhost:4200  (press Ctrl+C to stop)
call npm start
pause
