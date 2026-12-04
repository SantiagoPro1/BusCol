@echo off
rem BusCol sin internet: sirve app\build\web en http://localhost:8765 y abre el navegador.
rem No cierres esta ventana mientras expones.
cd /d "%~dp0app\build\web"
start "" "http://localhost:8765/#/mapa"
"C:\Users\santa\AppData\Local\Programs\Python\Python312\python.exe" -m http.server 8765 --bind 127.0.0.1
