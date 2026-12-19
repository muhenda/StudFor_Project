@echo off
REM Starts a single-process SeaweedFS (master + volume server + filer) for DEVELOPMENT.
REM 1. Download weed.exe (windows_amd64) from https://github.com/seaweedfs/seaweedfs/releases
REM    and put it in this folder.
REM 2. Run this file. The filer HTTP API is then at http://127.0.0.1:8888
REM    Keep these ports private: everything is bound to 127.0.0.1 - never port-forward them.
REM Ports: master 9333, volume 8082 (not 8080, which the StudFor API uses), filer 8888.
cd /d "%~dp0"
if not exist data mkdir data
weed.exe server -dir=data -ip=127.0.0.1 -ip.bind=127.0.0.1 -filer -master.port=9333 -volume.port=8082 -filer.port=8888
