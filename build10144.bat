@echo off
setlocal EnableDelayedExpansion
cd /d D:\Downloads\animeverse\animeverse
set LOG=D:\Downloads\animeverse\animeverse\build10144.log
set REL=D:\Downloads\animeverse\animeverse\release10144
set AAPT=C:\Users\Raihan\AppData\Local\Android\Sdk\build-tools\36.0.0\aapt.exe
set SIGNER=C:\Users\Raihan\AppData\Local\Android\Sdk\build-tools\36.0.0\apksigner.bat
echo [%date% %time%] BUILD 1.3.6+10144 START > "%LOG%"
if not exist "%REL%" mkdir "%REL%"
echo --- flutter pub get --- >> "%LOG%"
call flutter pub get >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo PUBGET_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
echo --- flutter analyze full --- >> "%LOG%"
call flutter analyze --no-fatal-infos >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo ANALYZE_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
echo --- flutter test --- >> "%LOG%"
call flutter test >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo TEST_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
rmdir /s /q .dart_tool\hooks_runner >> "%LOG%" 2>&1
rmdir /s /q .dart_tool\flutter_build >> "%LOG%" 2>&1
echo --- flutter build apk --split-per-abi --- >> "%LOG%"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build\debug-info-10144 >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo APK_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
echo --- flutter build windows --- >> "%LOG%"
call flutter build windows --release >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo WIN_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
echo --- ISCC installer --- >> "%LOG%"
"C:\Users\Raihan\AppData\Local\Programs\Inno Setup 6\ISCC.exe" windows_installer.iss >> "%LOG%" 2>&1
set ERR=%ERRORLEVEL%
echo ISCC_EXIT=%ERR% >> "%LOG%"
if %ERR% neq 0 goto :done
echo --- copy + rename to -10144 --- >> "%LOG%"
copy /y build\app\outputs\flutter-apk\app-arm64-v8a-release.apk "%REL%\app-arm64-v8a-release-10144.apk" >> "%LOG%" 2>&1
copy /y build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk "%REL%\app-armeabi-v7a-release-10144.apk" >> "%LOG%" 2>&1
copy /y build\app\outputs\flutter-apk\app-x86_64-release.apk "%REL%\app-x86_64-release-10144.apk" >> "%LOG%" 2>&1
copy /y build\windows\installer\Moko-Windows-Setup.exe "%REL%\Moko-Windows-Setup-10144.exe" >> "%LOG%" 2>&1
echo --- verify --- >> "%LOG%"
for %%A in (arm64-v8a armeabi-v7a x86_64) do (
  echo --- app-%%A-release-10144.apk --- >> "%LOG%"
  "%AAPT%" dump badging "%REL%\app-%%A-release-10144.apk" 2>&1 | findstr /C:"package:" >> "%LOG%"
  call "%SIGNER%" verify --print-certs "%REL%\app-%%A-release-10144.apk" >> "%LOG%" 2>&1
  echo SIGNER_EXIT=!ERRORLEVEL! >> "%LOG%"
  certutil -hashfile "%REL%\app-%%A-release-10144.apk" SHA256 >> "%LOG%" 2>&1
  dir "%REL%\app-%%A-release-10144.apk" >> "%LOG%" 2>&1
)
echo --- installer --- >> "%LOG%"
certutil -hashfile "%REL%\Moko-Windows-Setup-10144.exe" SHA256 >> "%LOG%" 2>&1
dir "%REL%\Moko-Windows-Setup-10144.exe" >> "%LOG%" 2>&1
:done
echo [%date% %time%] BUILD DONE >> "%LOG%"
