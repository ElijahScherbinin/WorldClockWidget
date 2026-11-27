@echo off
rem Запуск виджета мировых часов
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0WorldClockWidget.ps1"
