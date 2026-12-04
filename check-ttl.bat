@echo off
chcp 65001 > nul
:: Ищет адреса серверов матча в логе игры и по tracert определяет какой TTL ставить.
setlocal EnableDelayedExpansion

set "LOGDIR=%LOCALAPPDATA%\Runtime\Saved\Logs"
set "TMPTRACE=%TEMP%\rematch-ttl-trace.tmp"
set /a found=0

if not exist "%LOGDIR%\Runtime.log" (
    echo Лог игры не найден: "%LOGDIR%\Runtime.log"
    echo Лог должен появиться после запуска игры.
    goto end
)

echo Адреса серверов матча - из последних записей логов:
call :harvest "%LOGDIR%\Runtime.log"

if !found! EQU 0 (
    echo Ни одной строки UPendingNetGame::SendInitialJoin в логе нет.
    echo Зайди в матч хотя бы один раз - и запусти этот батник снова.
    goto end
)
call :show 1
call :show 2
call :show 3

echo:
echo Проверяю маршрут к каждому адресу.
echo:
for %%N in (1 2 3) do call :check %%N

echo:
echo Значение ставится в Rematch.bat: --dpi-desync-ttl=^<число^>
echo Если у разных серверов числа не совпадают - ставь меньшее.

:end
del "%TMPTRACE%" >nul 2>&1
echo:
pause
exit /b

:harvest
if not exist "%~1" exit /b
set "T1="
set "T2="
set "T3="
set "S1="
set "S2="
set "S3="
for /f "usebackq tokens=*" %%L in (`findstr /c:"SendInitialJoin" "%~1" 2^>nul ^<nul`) do (
    set "line=%%L"
    call :pick
)
call :add "!T1!" "!S1!"
call :add "!T2!" "!S2!"
call :add "!T3!" "!S3!"
exit /b

:pick
set "tail=!line:*RemoteAddr: =!"
if "!tail!"=="!line!" exit /b
for /f "tokens=1 delims=," %%A in ("!tail!") do set "cand=%%A"
for /f "tokens=1,2 delims=:" %%A in ("!cand!") do (set "ip=%%A" & set "port=%%B")
if not defined port exit /b
set "badport="
for /f "delims=0123456789" %%A in ("!port!") do set "badport=%%A"
if defined badport exit /b
set "lastoctet="
for /f "tokens=1-4 delims=." %%A in ("!ip!") do set "lastoctet=%%D"
if not defined lastoctet exit /b
set "badoctet="
for /f "delims=0123456789" %%A in ("!lastoctet!") do set "badoctet=%%A"
if defined badoctet exit /b
for /f "tokens=1 delims=]" %%A in ("!line!") do set "stamp=%%A]"
set "T3=!T2!"
set "T2=!T1!"
set "T1=!cand!"
set "S3=!S2!"
set "S2=!S1!"
set "S1=!stamp!"
exit /b

:add
set "cand=%~1"
set "stamp=%~2"
if not defined cand exit /b
if !found! GEQ 3 exit /b
for /f "tokens=1 delims=:" %%A in ("!cand!") do set "ip=%%A"
if defined SEEN_!ip! exit /b
set "SEEN_!ip!=1"
set /a found+=1
set "A!found!=!ip!"
set "P!found!=!cand!"
set "W!found!=!stamp!"
exit /b

:show
set "p=!P%~1!"
if not defined p exit /b
echo   %~1^) !p!   !W%~1!
exit /b

:check
set "ip=!A%~1!"
if not defined ip exit /b
set "addr=!P%~1!"
echo === [%~1/!found!] !addr!   !W%~1!
tracert -4 -d -h 20 -w 500 !ip! > "%TMPTRACE%" 2>&1
type "%TMPTRACE%"
set "FIRST="
set /a timedout=0
set /a answered=0
for /f "usebackq tokens=1,2,3,4" %%A in ("%TMPTRACE%") do (
    set "t1=%%A"
    set "t2=%%B"
    set "t3=%%C"
    set "t4=%%D"
    call :hop
)
if !answered! EQU 0 (
    echo --- Нет ответа ни с одного хопа.
    echo     Проверь, не глушит ли ICMP брандмауэр или VPN/TUN-адаптер.
) else if defined FIRST (
    echo --- Первый хоп без ответов: !FIRST!
    if "!FIRST!"=="1" echo     Молчит даже первый хоп - значение может быть занижено.
) else (
    echo --- таймаутов нет: игра должна работать и без zapret.
)
echo:
exit /b

:hop
set "nonnum="
for /f "delims=0123456789" %%D in ("!t1!") do set "nonnum=%%D"
if defined nonnum exit /b
if not "!t2!"=="*" (
    set /a answered+=1
    exit /b
)
if not "!t3!"=="*" (
    set /a answered+=1
    exit /b
)
if not "!t4!"=="*" (
    set /a answered+=1
    exit /b
)
set /a timedout+=1
if not defined FIRST set "FIRST=!t1!"
exit /b
