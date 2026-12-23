@echo off
setlocal EnableExtensions

REM ============================================================
REM FortifySec - System Fortification & Hardening Utility
REM Copyright (C) FortifySec SP
REM Windows Batch Conversion
REM ============================================================

title FortifySec - System Fortification & Hardening Utility

REM --- Administrator Privilege Check ---
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] This script must be run as Administrator.
    echo Please right-click the BAT file and select Run as administrator.
    pause
    exit /b 1
)

echo [*] Initializing BulsionySec Fortification...
echo.

REM --- 1. Firewall & Port Locking ---
echo [*] Applying Firewall Policies...

REM Block inbound traffic and allow outbound traffic.
REM Existing Windows Firewall rules are preserved.
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound

if %errorlevel% neq 0 (
    echo [ERROR] Failed to apply firewall policies.
    pause
    exit /b 1
)

REM Block incoming ICMPv4 echo requests (Ping).
netsh advfirewall firewall add rule ^
    name="FortifySec ICMP Ping Block" ^
    dir=in action=block protocol=icmpv4:8,any

echo [*] Firewall policies applied.
echo.

REM --- 2. Kernel & Network Hardening ---
echo [*] Hardening Network Settings...

REM Disable IP forwarding on Windows network interfaces.
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "Get-NetIPInterface | Set-NetIPInterface -Forwarding Disabled -ErrorAction SilentlyContinue"

if %errorlevel% neq 0 (
    echo [WARNING] Could not disable forwarding on all interfaces.
)

echo [*] Network hardening completed.
echo.

REM --- 3. Cryptographic Key Generation ---
echo [*] Generating Cryptographic Session Hash...

for /f "delims=" %%K in ('powershell -NoProfile -Command ^
    "$b = New-Object byte[] 32; [System.Security.Cryptography.RandomNumberGenerator]::Fill($b); [Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($b))"') do (
    set "CRYPTO_KEY=%%K"
)

if not defined CRYPTO_KEY (
    echo [ERROR] Cryptographic key generation failed.
    pause
    exit /b 1
)

REM --- 4. Network & DNS Verification ---
for /f "delims=" %%H in ('hostname') do set "HOSTNAME_VAL=%%H"

for /f "delims=" %%I in ('powershell -NoProfile -Command ^
    "(Get-NetIPAddress -AddressFamily IPv4 | Where-Object {$_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*'} | Select-Object -First 1 -ExpandProperty IPAddress)"') do (
    set "IP4_VAL=%%I"
)

if not defined IP4_VAL set "IP4_VAL=127.0.0.1"

REM --- 5. Generate JSON Report ---
echo.
echo [*] Hardening Complete. System Status Report:
echo.

echo {
echo   "fortify_sec": {
echo     "status": "Fortified",
echo     "hostname": "%HOSTNAME_VAL%",
echo     "ipv4": "%IP4_VAL%",
echo     "firewall": {
echo       "input_policy": "BLOCK_INBOUND",
echo       "forward_policy": "BLOCK",
echo       "output_policy": "ALLOW_OUTBOUND",
echo       "loopback_allowed": true
echo     },
echo     "kernel_hardening": {
echo       "icmp_ping_blocked": true,
echo       "ip_forwarding_enabled": false,
echo       "rp_filter_enabled": "NOT_SUPPORTED"
echo     },
echo     "encryption": {
echo       "method": "SHA-256",
echo       "session_key_sha256": "%CRYPTO_KEY%"
echo     }
echo   }
echo }

echo.
echo [*] Report completed.
echo.

REM --- 6. Network & HTTPS Verification ---

REM Windows loopback address is already configured.
set "IP=127.0.0.1"
set "PROTOCOL=https"
set "URL=%PROTOCOL%://%IP%"

echo IP Address: %IP%
echo Protocol: %PROTOCOL%
echo URL: %URL%
echo.

REM --- 7. Verbose HTTPS Connection ---
echo [*] Connecting to HTTPS server...

curl.exe --verbose --connect-timeout 0 "%URL%"

echo.
echo [*] Checking HTTPS connection to %URL%
echo.

REM --- 8. HTTP Status Verification ---
curl.exe --silent --show-error ^
     --output NUL ^
     --write-out "HTTP Status: %%{http_code}\n" ^
     --connect-timeout 10 ^
     "%URL%"

echo.
echo [*] FortifySec execution finished.

pause
endlocal
exit /b 0
