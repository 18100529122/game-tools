@echo off
chcp 65001 >nul
title 双点博物馆 存档词条编辑器
cd /d "%~dp0"
echo 正在启动编辑器（网页版）...
start "" http://127.0.0.1:8460
python -X utf8 server.py
pause
