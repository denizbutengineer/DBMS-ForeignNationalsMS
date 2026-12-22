@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem DBMS-Project portable PostgreSQL controller - Windows x64
rem Place Server.cmd and Server.conf in the Server-Side folder.
rem Only built-in cmd.exe and PostgreSQL portable binaries are required.
rem No Windows service, permanent PATH change, or framework installation.

set "ROOT=%~dp0"
set "PG_BIN=%ROOT%PostgreSQL\bin"
set "CFG_FILE=%ROOT%Server.conf"
set "PG_HOST=127.0.0.1"
set "PG_PORT=5432"
set "PG_DATA=Data\PostgreSQL"
set "PG_LOG=Logs\postgresql.log"
set "PG_TIMEOUT=30"

if "%~1"=="" goto :help
if /I "%~1"=="help" goto :help
if /I "%~1"=="--help" goto :help
if /I "%~1"=="-h" goto :help

set "COMMAND=%~1"
if /I "%COMMAND%"=="init" goto :command_ok
if /I "%COMMAND%"=="start" goto :command_ok
if /I "%COMMAND%"=="stop" goto :command_ok
if /I "%COMMAND%"=="status" goto :command_ok
echo [ERROR] Unknown command: %COMMAND%
goto :usage_error

:command_ok
shift

:parse_args
if "%~1"=="" goto :read_config
if /I "%~1"=="--config" (
    if "%~2"=="" goto :missing_value
    set "CFG_FILE=%~2"
    set "CFG_EXPLICIT=1"
    shift
    shift
    goto :parse_args
)
if /I "%~1"=="--host" (
    if "%~2"=="" goto :missing_value
    set "ARG_HOST=%~2"
    shift
    shift
    goto :parse_args
)
if /I "%~1"=="--port" (
    if "%~2"=="" goto :missing_value
    set "ARG_PORT=%~2"
    shift
    shift
    goto :parse_args
)
if /I "%~1"=="--data-dir" (
    if "%~2"=="" goto :missing_value
    set "ARG_DATA=%~2"
    shift
    shift
    goto :parse_args
)
if /I "%~1"=="--log-file" (
    if "%~2"=="" goto :missing_value
    set "ARG_LOG=%~2"
    shift
    shift
    goto :parse_args
)
if /I "%~1"=="--timeout" (
    if "%~2"=="" goto :missing_value
    set "ARG_TIMEOUT=%~2"
    shift
    shift
    goto :parse_args
)
echo [ERROR] Unknown option: %~1
goto :usage_error

:missing_value
echo [ERROR] Missing value for option: %~1
goto :usage_error

:read_config
rem The default config is optional. An explicitly specified config must exist.
if not exist "%CFG_FILE%" (
    if defined CFG_EXPLICIT (
        echo [ERROR] Config file not found: "%CFG_FILE%"
        exit /b 2
    )
    goto :apply_overrides
)
rem Config format: KEY=VALUE, no quotes, no spaces around the equals sign.
rem Blank lines, # comments, and ; comments are ignored.
for /f "usebackq tokens=1,* delims== eol=#" %%A in ("%CFG_FILE%") do (
    if /I "%%A"=="HOST" set "PG_HOST=%%B"
    if /I "%%A"=="PORT" set "PG_PORT=%%B"
    if /I "%%A"=="DATA_DIR" set "PG_DATA=%%B"
    if /I "%%A"=="LOG_FILE" set "PG_LOG=%%B"
    if /I "%%A"=="TIMEOUT" set "PG_TIMEOUT=%%B"
)

:apply_overrides
if defined ARG_HOST set "PG_HOST=%ARG_HOST%"
if defined ARG_PORT set "PG_PORT=%ARG_PORT%"
if defined ARG_DATA set "PG_DATA=%ARG_DATA%"
if defined ARG_LOG set "PG_LOG=%ARG_LOG%"
if defined ARG_TIMEOUT set "PG_TIMEOUT=%ARG_TIMEOUT%"

rem Validate configuration
if not defined PG_PORT goto :invalid_port
if not defined PG_TIMEOUT goto :invalid_timeout
if not defined PG_HOST goto :invalid_host
if not defined PG_DATA goto :invalid_path
if not defined PG_LOG goto :invalid_path

echo(%PG_PORT%| findstr /R /X /C:"[0-9][0-9]*" >nul
if errorlevel 1 goto :invalid_port
if not "%PG_PORT:~5,1%"=="" goto :invalid_port

set "PADDED_PORT=00000%PG_PORT%"
set "PADDED_PORT=%PADDED_PORT:~-5%"
set /a "CHECK_PORT=1%PADDED_PORT%-100000" >nul 2>&1
if errorlevel 1 goto :invalid_port
if %CHECK_PORT% LSS 1 goto :invalid_port
if %CHECK_PORT% GTR 65535 goto :invalid_port

echo(%PG_TIMEOUT%| findstr /R /X /C:"[0-9][0-9]*" >nul
if errorlevel 1 goto :invalid_timeout
if not "%PG_TIMEOUT:~3,1%"=="" goto :invalid_timeout

set "PADDED_TIMEOUT=000%PG_TIMEOUT%"
set "PADDED_TIMEOUT=%PADDED_TIMEOUT:~-3%"
set /a "CHECK_TIMEOUT=1%PADDED_TIMEOUT%-1000" >nul 2>&1
if errorlevel 1 goto :invalid_timeout
if %CHECK_TIMEOUT% LSS 1 goto :invalid_timeout
if %CHECK_TIMEOUT% GTR 300 goto :invalid_timeout

echo(%PG_HOST%| findstr /R /X /C:"[A-Za-z0-9.:-][A-Za-z0-9.:-]*" >nul
if errorlevel 1 goto :invalid_host

rem Resolve relative data/log paths against Server.cmd, not current terminal.
if not "%PG_DATA:~1,1%"==":" if not "%PG_DATA:~0,2%"=="\\" set "PG_DATA=%ROOT%%PG_DATA%"
if not "%PG_LOG:~1,1%"==":" if not "%PG_LOG:~0,2%"=="\\" set "PG_LOG=%ROOT%%PG_LOG%"
for %%I in ("%PG_DATA%") do set "PG_DATA=%%~fI"
for %%I in ("%PG_LOG%") do (
    set "PG_LOG=%%~fI"
    set "PG_LOG_DIR=%%~dpI"
)
set "PATH=%PG_BIN%;%PATH%"

if /I "%COMMAND%"=="init" goto :init
if /I "%COMMAND%"=="start" goto :start
if /I "%COMMAND%"=="stop" goto :stop
if /I "%COMMAND%"=="status" goto :status
exit /b 2

:help
echo.
echo DBMS-Project - Portable PostgreSQL Server Controller
echo ====================================================
echo Usage: Server.cmd ^<command^> [options]
echo.
echo Commands:
echo   help       Show this help menu.
echo   init       Initialize a database cluster (run once per data directory).
echo   start      Start PostgreSQL using the configured host and port.
echo   stop       Stop PostgreSQL safely (fast shutdown).
echo   status     Show process status and check configured TCP endpoint.
echo.
echo Options (usable after init, start, stop, or status):
echo   --config ^<file^>      Use a different config file.
echo   --host ^<address^>    Override HOST (default: 127.0.0.1).
echo   --port ^<1-65535^>    Override PORT (default: 5432).
echo   --data-dir ^<path^>   Override DATA_DIR.
echo   --log-file ^<path^>   Override LOG_FILE.
echo   --timeout ^<1-300^>   Override TIMEOUT in seconds.
echo.
echo Config file: Server.conf (optional, next to Server.cmd)
echo   HOST=127.0.0.1
echo   PORT=5432
echo   DATA_DIR=Data\PostgreSQL
echo   LOG_FILE=Logs\postgresql.log
echo   TIMEOUT=30
echo.
echo Priority: command-line option ^> config file ^> built-in default.
echo Relative data/log paths are relative to the Server.cmd folder.
echo --config paths are relative to the current terminal directory.
echo.
echo Examples:
echo   Server.cmd init
echo   Server.cmd start
echo   Server.cmd start --port 5433
echo   Server.cmd start --config "C:\Configs\server-test.conf"
echo   Server.cmd status --data-dir "Data\PostgreSQL"
echo   Server.cmd stop
echo.
echo Notes:
echo   - First-time init prompts for a postgres administrator password.
echo   - No Windows service or permanent PATH modification.
echo   - HOST=127.0.0.1 restricts connections to this computer.
echo   - Changing the port in config requires stopping and restarting.
echo   - If port 5432 is busy, set another PORT in Server.conf.
echo   - Create the FNMS database once with psql (see README-SETUP.md):
echo       psql -U postgres -c "CREATE DATABASE fnms ENCODING 'UTF8' TEMPLATE template0;"
echo       psql -U postgres -d fnms -f database\initialization\init_database.sql
echo   - Set PGCLIENTENCODING=UTF8 before running psql on Windows.
echo   - Stop PostgreSQL before copying/moving its data directory.
echo.
exit /b 0

:usage_error
echo Run Server.cmd help for syntax.
exit /b 2

:invalid_port
echo [ERROR] PORT must be a decimal integer between 1 and 65535.
exit /b 2
:invalid_timeout
echo [ERROR] TIMEOUT must be an integer between 1 and 300 seconds.
exit /b 2
:invalid_host
echo [ERROR] HOST must be a hostname or IP address without spaces.
exit /b 2
:invalid_path
echo [ERROR] DATA_DIR and LOG_FILE cannot be empty.
exit /b 2

:init
if not exist "%PG_BIN%\initdb.exe" (
    echo [ERROR] PostgreSQL\bin\initdb.exe not found.
    exit /b 1
)
if exist "%PG_DATA%\PG_VERSION" (
    echo [INFO] Database cluster already initialized: "%PG_DATA%"
    echo [INFO] Existing data was not changed.
    exit /b 0
)
for %%I in ("%PG_DATA%") do if not exist "%%~dpI" mkdir "%%~dpI" || (
    echo [ERROR] Could not create the data parent directory.
    exit /b 1
)
echo [INFO] Initializing cluster: "%PG_DATA%"
echo [INFO] Set a password for PostgreSQL superuser postgres.
"%PG_BIN%\initdb.exe" -D "%PG_DATA%" -U postgres -A scram-sha-256 -E UTF8 --locale=C -W
if errorlevel 1 (
    echo [ERROR] Initialization failed. Check the error above.
    echo [INFO] If the data directory contains files, inspect them first.
    exit /b 1
)
echo [OK] Cluster initialized. Next: Server.cmd start
exit /b 0

:start
if not exist "%PG_BIN%\pg_ctl.exe" (
    echo [ERROR] PostgreSQL\bin\pg_ctl.exe not found.
    exit /b 1
)
if not exist "%PG_DATA%\PG_VERSION" (
    echo [ERROR] Database cluster is not initialized: "%PG_DATA%"
    echo [INFO] Run Server.cmd init first.
    exit /b 1
)
"%PG_BIN%\pg_ctl.exe" -D "%PG_DATA%" status >nul 2>&1
if not errorlevel 1 (
    echo [INFO] PostgreSQL is already running for this data directory.
    echo [INFO] Checking configured endpoint %PG_HOST%:%PG_PORT% ...
    goto :check_endpoint
)
if not exist "%PG_LOG_DIR%" mkdir "%PG_LOG_DIR%" || (
    echo [ERROR] Could not create log directory: "%PG_LOG_DIR%"
    exit /b 1
)
echo [INFO] Starting PostgreSQL at %PG_HOST%:%PG_PORT% ...
"%PG_BIN%\pg_ctl.exe" -D "%PG_DATA%" -l "%PG_LOG%" -o "-h %PG_HOST% -p %PG_PORT%" -w -t %PG_TIMEOUT% start
if errorlevel 1 (
    echo [ERROR] PostgreSQL did not start at %PG_HOST%:%PG_PORT%.
    echo [INFO] Read log: "%PG_LOG%"
    echo [INFO] Possible port conflict. To inspect listeners, run:
    echo        netstat -ano ^| findstr /C:":%PG_PORT% "
    exit /b 1
)
echo [OK] PostgreSQL process started.
goto :check_endpoint

:check_endpoint
rem pg_ctl status identifies the cluster process; pg_isready checks TCP reachability.
rem A responding address/port alone does not prove it belongs to this cluster.
if not exist "%PG_BIN%\pg_isready.exe" (
    echo [WARN] pg_isready.exe is missing. TCP endpoint could not be checked.
    exit /b 0
)
"%PG_BIN%\pg_isready.exe" -q -h "%PG_HOST%" -p "%PG_PORT%" -t 3 >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Cluster is running, but %PG_HOST%:%PG_PORT% is not accepting connections.
    echo [INFO] The actual port may differ from Server.conf or --port.
    echo [INFO] Run Server.cmd stop, then Server.cmd start with the desired port.
    exit /b 3
)
echo [OK] PostgreSQL endpoint %PG_HOST%:%PG_PORT% is accepting connections.
echo [INFO] Connect with DbGate or psql. First run: install the fnms database (README-SETUP.md).
exit /b 0

:stop
if not exist "%PG_BIN%\pg_ctl.exe" (
    echo [ERROR] PostgreSQL\bin\pg_ctl.exe not found.
    exit /b 1
)
if not exist "%PG_DATA%\PG_VERSION" (
    echo [INFO] No initialized cluster exists at "%PG_DATA%".
    exit /b 0
)
"%PG_BIN%\pg_ctl.exe" -D "%PG_DATA%" status >nul 2>&1
if errorlevel 1 (
    echo [INFO] PostgreSQL is not running for this data directory.
    exit /b 0
)
echo [INFO] Stopping PostgreSQL safely...
"%PG_BIN%\pg_ctl.exe" -D "%PG_DATA%" -m fast -w -t %PG_TIMEOUT% stop
if errorlevel 1 (
    echo [ERROR] PostgreSQL could not be stopped.
    exit /b 1
)
echo [OK] PostgreSQL stopped.
exit /b 0

:status
if not exist "%PG_BIN%\pg_ctl.exe" (
    echo [ERROR] PostgreSQL\bin\pg_ctl.exe not found.
    exit /b 1
)
if not exist "%PG_DATA%\PG_VERSION" (
    echo [INFO] Database cluster is not initialized: "%PG_DATA%"
    exit /b 1
)
echo [INFO] Checking cluster: "%PG_DATA%"
"%PG_BIN%\pg_ctl.exe" -D "%PG_DATA%" status
if errorlevel 1 exit /b 1
if not exist "%PG_BIN%\pg_isready.exe" (
    echo [WARN] pg_isready.exe not found; only process status was checked.
    exit /b 0
)
"%PG_BIN%\pg_isready.exe" -q -h "%PG_HOST%" -p "%PG_PORT%" -t 3 >nul 2>&1
if errorlevel 1 (
    echo [WARN] Process is running, but configured endpoint %PG_HOST%:%PG_PORT% is not ready.
    echo [INFO] The running server may be using a different port.
    exit /b 3
)
echo [OK] Configured endpoint %PG_HOST%:%PG_PORT% is accepting connections.
exit /b 0
