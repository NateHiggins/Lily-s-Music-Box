@echo off
setlocal
echo Orison V4  /  Open House rehearsal  /  this computer only
echo When the server prints Open House below, keep this window open.
echo Start Orison.exe, choose 8, leave the address blank and press Enter.
echo In the city press Home to find players or join Street Chorus.
echo Press Ctrl+C here to stop the rehearsal.
python -B "%~dp0orison_club.py" --open-house --bind 127.0.0.1
if errorlevel 1 (
    echo Could not start. Check that Python 3.10 or newer is installed and the club is closed.
    pause
    exit /b 1
)
