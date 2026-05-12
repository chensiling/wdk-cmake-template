@echo off
setlocal EnableExtensions EnableDelayedExpansion

set "PROJECT_ROOT=%~dp0"
cd /d "%PROJECT_ROOT%"

set "ARCH=%~1"
if "%ARCH%"=="" set "ARCH=x64"

if /I "%ARCH%"=="x64" (
    set "ARCH=x64"
    set "INTELLISENSE_MODE=windows-msvc-x64"
    set "ARCH_DEFINES=_AMD64_|AMD64|_WIN64|WIN64"
) else if /I "%ARCH%"=="x86" (
    set "ARCH=x86"
    set "INTELLISENSE_MODE=windows-msvc-x86"
    set "ARCH_DEFINES=_X86_=1|i386=1|STD_CALL"
) else if /I "%ARCH%"=="arm64" (
    set "ARCH=arm64"
    set "INTELLISENSE_MODE=windows-msvc-arm64"
    set "ARCH_DEFINES=_ARM64_|ARM64|_WIN64|WIN64"
) else (
    echo Unsupported architecture: %ARCH%
    echo Usage: setup_vscode.bat [x64^|x86^|arm64]
    exit /b 1
)

set "WDK_ROOT=%WindowsSdkDir%"
if not defined WDK_ROOT set "WDK_ROOT=C:\Program Files (x86)\Windows Kits\10"

:trim_wdk_root
if "!WDK_ROOT:~-1!"=="\" (
    set "WDK_ROOT=!WDK_ROOT:~0,-1!"
    goto trim_wdk_root
)

if not exist "!WDK_ROOT!\Include" (
    echo WDK include directory was not found: !WDK_ROOT!\Include
    echo Install the Windows Driver Kit, or run this from a Developer Command Prompt.
    exit /b 1
)

set "WDK_VERSION="
for /f "delims=" %%D in ('dir /b /ad /o-n "!WDK_ROOT!\Include\10.*" 2^>nul') do (
    if not defined WDK_VERSION (
        if exist "!WDK_ROOT!\Include\%%D\km\ntddk.h" (
            if exist "!WDK_ROOT!\Lib\%%D\km\%ARCH%\ntoskrnl.lib" (
                set "WDK_VERSION=%%D"
            )
        )
    )
)

if not defined WDK_VERSION (
    echo Could not find a usable WDK for %ARCH% under: !WDK_ROOT!
    echo Expected ntddk.h and km\%ARCH%\ntoskrnl.lib.
    exit /b 1
)

set "CL_PATH="
if defined VCToolsInstallDir (
    if exist "%VCToolsInstallDir%bin\Hostx64\%ARCH%\cl.exe" (
        set "CL_PATH=%VCToolsInstallDir%bin\Hostx64\%ARCH%\cl.exe"
    )
)

if not defined CL_PATH (
    set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
    if exist "!VSWHERE!" (
        for /f "usebackq delims=" %%I in (`"!VSWHERE!" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
            set "VS_INSTALL=%%I"
        )
    )
)

if not defined CL_PATH (
    if defined VS_INSTALL (
        for /f "delims=" %%D in ('dir /b /ad /o-n "!VS_INSTALL!\VC\Tools\MSVC" 2^>nul') do (
            if not defined CL_PATH (
                if exist "!VS_INSTALL!\VC\Tools\MSVC\%%D\bin\Hostx64\%ARCH%\cl.exe" (
                    set "CL_PATH=!VS_INSTALL!\VC\Tools\MSVC\%%D\bin\Hostx64\%ARCH%\cl.exe"
                )
            )
        )
    )
)

if not defined CL_PATH (
    for %%E in (BuildTools Community Professional Enterprise) do (
        if not defined CL_PATH (
            for /f "delims=" %%D in ('dir /b /ad /o-n "C:\Program Files\Microsoft Visual Studio\2022\%%E\VC\Tools\MSVC" 2^>nul') do (
                if not defined CL_PATH (
                    if exist "C:\Program Files\Microsoft Visual Studio\2022\%%E\VC\Tools\MSVC\%%D\bin\Hostx64\%ARCH%\cl.exe" (
                        set "CL_PATH=C:\Program Files\Microsoft Visual Studio\2022\%%E\VC\Tools\MSVC\%%D\bin\Hostx64\%ARCH%\cl.exe"
                    )
                )
            )
        )
    )
)

if not defined CL_PATH (
    echo Could not find MSVC cl.exe for %ARCH%.
    echo Install Visual Studio Build Tools with the MSVC C/C++ toolchain.
    exit /b 1
)

set "WDK_ROOT_JSON=!WDK_ROOT:\=/!"
set "CL_PATH_JSON=!CL_PATH:\=/!"
set "CMAKE_GENERATOR_NAME=Visual Studio 17 2022"

if not "!CL_PATH_JSON:/18/=!"=="!CL_PATH_JSON!" (
    set "CMAKE_GENERATOR_NAME=Visual Studio 18 2026"
) else if not "!CL_PATH_JSON:/2026/=!"=="!CL_PATH_JSON!" (
    set "CMAKE_GENERATOR_NAME=Visual Studio 18 2026"
) else if not "!CL_PATH_JSON:/2022/=!"=="!CL_PATH_JSON!" (
    set "CMAKE_GENERATOR_NAME=Visual Studio 17 2022"
) else if not "!CL_PATH_JSON:/2019/=!"=="!CL_PATH_JSON!" (
    set "CMAKE_GENERATOR_NAME=Visual Studio 16 2019"
) else if not "!CL_PATH_JSON:/2017/=!"=="!CL_PATH_JSON!" (
    set "CMAKE_GENERATOR_NAME=Visual Studio 15 2017"
)

if exist "build\CMakeCache.txt" (
    for /f "tokens=1,* delims==" %%A in ('findstr /B /C:"CMAKE_GENERATOR:INTERNAL=" "build\CMakeCache.txt" 2^>nul') do (
        set "CMAKE_GENERATOR_NAME=%%B"
    )
)

if not exist ".vscode" mkdir ".vscode"

> ".vscode\c_cpp_properties.json" (
    echo {
    echo   "version": 4,
    echo   "configurations": [
    echo     {
    echo       "name": "WinKernel-%ARCH%",
    echo       "compilerPath": "!CL_PATH_JSON!",
    echo       "intelliSenseMode": "!INTELLISENSE_MODE!",
    echo       "cStandard": "c17",
    echo       "includePath": [
    echo         "${workspaceFolder}/src",
    echo         "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/km",
    echo         "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/shared",
    echo         "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/ucrt"
    echo       ],
    echo       "defines": [
    echo         "POOL_NX_OPTIN=1",
    echo         "UNICODE",
    echo         "_UNICODE",
    echo         "WINVER=0x0A00",
    echo         "_WIN32_WINNT=0x0A00",
    echo         "NTDDI_VERSION=NTDDI_WIN10_VB",
)

set "DEFINE_INDEX=0"
for %%D in ("!ARCH_DEFINES:|=" "!") do (
    set /a DEFINE_INDEX+=1 >nul
    set "CURRENT_DEFINE=%%~D"
    if "!DEFINE_INDEX!"=="1" (
        >> ".vscode\c_cpp_properties.json" echo         "!CURRENT_DEFINE!",
    ) else if "!DEFINE_INDEX!"=="2" (
        >> ".vscode\c_cpp_properties.json" echo         "!CURRENT_DEFINE!",
    ) else if "!DEFINE_INDEX!"=="3" (
        if /I "%ARCH%"=="x86" (
            >> ".vscode\c_cpp_properties.json" echo         "!CURRENT_DEFINE!"
        ) else (
            >> ".vscode\c_cpp_properties.json" echo         "!CURRENT_DEFINE!",
        )
    ) else (
        >> ".vscode\c_cpp_properties.json" echo         "!CURRENT_DEFINE!"
    )
)

>> ".vscode\c_cpp_properties.json" (
    echo       ],
    echo       "browse": {
    echo         "path": [
    echo           "${workspaceFolder}/src",
    echo           "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/km",
    echo           "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/shared",
    echo           "!WDK_ROOT_JSON!/Include/!WDK_VERSION!/ucrt"
    echo         ],
    echo         "limitSymbolsToIncludedHeaders": true
    echo       }
    echo     }
    echo   ]
    echo }
)

> ".vscode\settings.json" (
    echo {
    echo   "cmake.buildDirectory": "${workspaceFolder}/build",
    echo   "cmake.generator": "!CMAKE_GENERATOR_NAME!",
    echo   "cmake.configureArgs": [
    echo     "-A",
    echo     "%ARCH%"
    echo   ],
    echo   "cmake.configureSettings": {
    echo     "WDK_ARCH": "%ARCH%",
    echo     "WDK_ROOT": "!WDK_ROOT_JSON!"
    echo   }
    echo }
)

echo Generated VS Code configuration:
echo   .vscode\c_cpp_properties.json
echo   .vscode\settings.json
echo.
echo WDK root: !WDK_ROOT!
echo WDK version: !WDK_VERSION!
echo MSVC compiler: !CL_PATH!
echo CMake generator: !CMAKE_GENERATOR_NAME!
echo Architecture: %ARCH%

endlocal
