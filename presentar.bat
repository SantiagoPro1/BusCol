@echo off
cd /d "%~dp0"
echo Iniciando FarmaControl Observatorio (Tablero Streamlit)...
".venv\Scripts\streamlit.exe" run tablero\app.py
