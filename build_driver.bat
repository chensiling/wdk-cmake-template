@echo off
setlocal EnableExtensions EnableDelayedExpansion

set "PROJECT_ROOT=%~dp0"
cd /d "%PROJECT_ROOT%"
for %%I in ("%CD%") do set "DRIVER_PROJECT_NAME=%%~nxI"

set "ARCH=x64"
set "INF_ARCH=amd64"
set "CONFIG=Debug"
set "CMAKE_TEMPLATE=build_config\CMakeLists.txt.template"
set "DEFAULT_CMAKE_GENERATOR=Visual Studio 17 2022"

set "ARG1=%~1"
set "ARG2=%~2"
if defined ARG1 if /I "!ARG1!"=="clean" (
    set "CLEANED_ANY=0"
    if exist "CMakeLists.txt" (
        del /q "CMakeLists.txt"
        echo   Removed CMakeLists.txt.
        set "CLEANED_ANY=1"
    )
    if exist "build" (
        rmdir /s /q "build"
        echo   Removed build directory.
        set "CLEANED_ANY=1"
    )
    if "!CLEANED_ANY!"=="0" echo   No build artifacts to clean.
    exit /b 0
)

if defined ARG1 if /I "!ARG1!"=="strip" (
    call :StripBuild
    exit /b !errorlevel!
)

if defined ARG1 (
    if /I "!ARG1!"=="x64" (
        if defined ARG2 set "CONFIG=!ARG2!"
    ) else if /I "!ARG1!"=="amd64" (
        if defined ARG2 set "CONFIG=!ARG2!"
    ) else if /I "!ARG1!"=="x86_64" (
        if defined ARG2 set "CONFIG=!ARG2!"
    ) else if /I "!ARG1!"=="x86" (
        echo Unsupported architecture: !ARG1!
        echo This driver project only supports x64.
        exit /b 1
    ) else if /I "!ARG1!"=="Win32" (
        echo Unsupported architecture: !ARG1!
        echo This driver project only supports x64.
        exit /b 1
    ) else if /I "!ARG1!"=="arm64" (
        echo Unsupported architecture: !ARG1!
        echo This driver project only supports x64.
        exit /b 1
    ) else (
        set "CONFIG=!ARG1!"
        if defined ARG2 (
            echo Unsupported arguments: !ARG1! !ARG2!
            echo Usage: build_driver.bat [x64^|amd64^|x86_64] [Debug^|Release]
            echo    or: build_driver.bat [Debug^|Release]
            exit /b 1
        )
    )
)

where cmake >nul 2>nul
if errorlevel 1 (
    echo cmake was not found in PATH.
    echo Install CMake or add it to PATH, then run this script again.
    exit /b 1
)

set "CACHE_GENERATOR="
set "CACHE_ARCH="
if exist "build\CMakeCache.txt" (
    for /f "tokens=1,* delims==" %%A in ('findstr /B /C:"CMAKE_GENERATOR:INTERNAL=" "build\CMakeCache.txt" 2^>nul') do set "CACHE_GENERATOR=%%B"
    for /f "tokens=1,* delims==" %%A in ('findstr /B /C:"CMAKE_GENERATOR_PLATFORM:INTERNAL=" "build\CMakeCache.txt" 2^>nul') do set "CACHE_ARCH=%%B"
)

if not defined CMAKE_GENERATOR_NAME (
    if defined CACHE_GENERATOR (
        set "CMAKE_GENERATOR_NAME=!CACHE_GENERATOR!"
    ) else (
        set "CMAKE_GENERATOR_NAME=!DEFAULT_CMAKE_GENERATOR!"
    )
)

if defined CACHE_GENERATOR (
    if /I not "!CACHE_GENERATOR!"=="!CMAKE_GENERATOR_NAME!" (
        echo Existing build directory was configured for "!CACHE_GENERATOR!".
        echo Requested generator is "!CMAKE_GENERATOR_NAME!".
        echo Delete the build directory, or set CMAKE_GENERATOR_NAME=!CACHE_GENERATOR!
        exit /b 1
    )
)

if defined CACHE_ARCH (
    if /I not "!CACHE_ARCH!"=="x64" (
        echo Existing build directory was configured for !CACHE_ARCH!, but this project only supports x64.
        echo Delete the build directory and rerun build_driver.bat.
        exit /b 1
    )
)

cmake --help | findstr /C:"!CMAKE_GENERATOR_NAME!" >nul 2>nul
if errorlevel 1 (
    echo The installed CMake does not support generator: !CMAKE_GENERATOR_NAME!
    echo Set CMAKE_GENERATOR_NAME to a supported generator, for example:
    echo   set CMAKE_GENERATOR_NAME=Visual Studio 18 2026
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

if not exist "CMakeLists.txt" (
    if not exist "!CMAKE_TEMPLATE!" (
        echo CMakeLists.txt was not found, and template was not found: !CMAKE_TEMPLATE!
        exit /b 1
    )
    echo CMakeLists.txt was not found. Generating it from !CMAKE_TEMPLATE!...
    copy /Y "!CMAKE_TEMPLATE!" "CMakeLists.txt" >nul
    if errorlevel 1 exit /b 1
) else (
    echo Found existing CMakeLists.txt. Using it for build.
)

set "WDK_ROOT_CMAKE=!WDK_ROOT:\=/!"
set "CMAKE_CONFIG_ARGS="
for %%V in (
    DRIVER_EXTRA_LIBS
    DRIVER_EXTRA_INCLUDE_DIRS
    DRIVER_EXTRA_COMPILE_DEFINITIONS
    DRIVER_EXTRA_COMPILE_OPTIONS
    DRIVER_EXTRA_LINK_OPTIONS
    DRIVER_DISABLED_WARNINGS
    DRIVER_ENTRY_POINT
    DRIVER_OPTIMIZATION
    DRIVER_WARNING_LEVEL
    DRIVER_WARNINGS_AS_ERRORS
) do (
    if defined %%V (
        set "CMAKE_CONFIG_ARGS=!CMAKE_CONFIG_ARGS! -D%%V:STRING=!%%V!"
    )
)

echo.
echo Configuring driver project...
echo   Generator: !CMAKE_GENERATOR_NAME!
echo   Architecture: !ARCH!
echo   Configurations: Debug, Release
echo   WDK root: !WDK_ROOT!
echo.

cmake -S . -B build -G "!CMAKE_GENERATOR_NAME!" -A !ARCH! -DWDK_ARCH=!ARCH! -DWDK_ROOT="!WDK_ROOT_CMAKE!" !CMAKE_CONFIG_ARGS!
if errorlevel 1 exit /b 1

for %%C in (Debug Release) do (
    echo.
    echo Building driver ^(%%C^)...
    cmake --build build --config %%C
    if errorlevel 1 exit /b 1
)

echo.
echo Generating installation files...
if exist "driver_files\*.inf" (
    call :FindStampInf
    if errorlevel 1 exit /b 1

    echo   StampInf: !STAMPINF_EXE!
    echo   INF architecture: !INF_ARCH!
    for %%C in (Debug Release) do (
        for %%F in ("driver_files\*.inf") do (
            set "INF_DEST=build\%%C\%%~nxF"
            if not exist "build\%%C" mkdir "build\%%C"
            copy /Y "%%~fF" "!INF_DEST!" >nul
            if errorlevel 1 exit /b 1
            "!STAMPINF_EXE!" -f "!INF_DEST!" -a !INF_ARCH! -d * -v *
            if errorlevel 1 exit /b 1
            echo   !INF_DEST!
        )
    )
) else (
    echo   No INF files found under driver_files.
)

echo.
echo Build finished:
echo   build\Debug\!DRIVER_PROJECT_NAME!.sys
echo   build\Release\!DRIVER_PROJECT_NAME!.sys

call :StripBuild
exit /b 0

:StripBuild
if not exist "build" exit /b 0
set "STRIP_TEMP=%TEMP%\driver_strip_!RANDOM!"
for %%C in (Debug Release) do (
    if exist "build\%%C\*.sys" (
        mkdir "!STRIP_TEMP!\%%C" 2>nul
        copy /Y "build\%%C\*.sys" "!STRIP_TEMP!\%%C\" >nul 2>nul
        copy /Y "build\%%C\*.pdb" "!STRIP_TEMP!\%%C\" >nul 2>nul
        del /q "!STRIP_TEMP!\%%C\vc*.pdb" 2>nul
    )
)
rmdir /s /q "build"
xcopy "!STRIP_TEMP!\*" "build\" /E /Y /Q >nul
rmdir /s /q "!STRIP_TEMP!" 2>nul
echo   Stripped intermediates ^(kept .sys and .pdb^).
exit /b 0

:FindStampInf
set "STAMPINF_EXE="
for /f "delims=" %%I in ('dir /b /ad /o-n "!WDK_ROOT!\bin\10.*" 2^>nul') do (
    if not defined STAMPINF_EXE (
        if exist "!WDK_ROOT!\bin\%%I\x64\stampinf.exe" set "STAMPINF_EXE=!WDK_ROOT!\bin\%%I\x64\stampinf.exe"
    )
)

if not defined STAMPINF_EXE (
    if exist "!WDK_ROOT!\bin\x64\stampinf.exe" set "STAMPINF_EXE=!WDK_ROOT!\bin\x64\stampinf.exe"
)

if not defined STAMPINF_EXE (
    echo   stampinf.exe was not found under !WDK_ROOT!\bin.
    echo   Install the Windows Driver Kit, or run this from a WDK-enabled Developer Command Prompt.
    exit /b 1
)

exit /b 0
