@echo off
rem Copies the latest builds into the web flasher's firmware folder.
rem Build first: idf.py build in updateoldprop and in pixelprops.
setlocal
set REPO=%~dp0..\..\..
set OUT=%~dp0firmware
copy /Y "%REPO%\updateoldprop\build\bootloader\bootloader.bin" "%OUT%\bootloader.bin" || goto fail
copy /Y "%REPO%\updateoldprop\build\ota_data_initial.bin" "%OUT%\ota_data_initial.bin" || goto fail
copy /Y "%REPO%\updateoldprop\build\hoopfx.bin" "%OUT%\updater.bin" || goto fail
copy /Y "%REPO%\pixelprops\build\pixel_props.bin" "%OUT%\pixel_props.bin" || goto fail
echo Done. Upload the flasher folder and web-flasher.html.
exit /b 0
:fail
echo A file was missing - build both projects first.
exit /b 1
