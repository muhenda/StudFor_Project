@echo off
REM Starts the StudFor API with PHP's built-in server (development only).
REM For Apache (recommended, as in the guide) see apache-vhost.conf instead.
cd /d "%~dp0"
echo StudFor API running on http://127.0.0.1:8080  (Ctrl+C to stop)
php -S 127.0.0.1:8080 -t public
