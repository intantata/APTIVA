@echo off
cd /d "%~dp0backend"
start "Backend" cmd /k php artisan serve
cd /d "%~dp0Facelog-ml"
start "Wajah" cmd /k venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8001
start "Ngrok" cmd /k ngrok http --url=strongbox-uninstall-motto.ngrok-free.dev 8000
cd /d "%~dp0admin-web"
start "Admin" cmd /k npm run dev