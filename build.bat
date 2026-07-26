@echo off
set INCLUDE=D:\masm32\include
set LIB=D:\masm32\lib
set PATH=D:\masm32\bin;%PATH%

ml /c /coff /Cp /nologo TOMORIN.asm
if errorlevel 1 goto :error

ml /c /coff /Cp /nologo AIDA64.asm
if errorlevel 1 goto :error

ml /c /coff /Cp /nologo LZ4DEPACK.asm
if errorlevel 1 goto :error

rc /r app.rc
if errorlevel 1 goto :error

link /SUBSYSTEM:WINDOWS /RELEASE /ENTRY:start /NODEFAULTLIB ^
     /OPT:NOWIN98 /OPT:REF /OPT:ICF ^
     /MERGE:.rdata=.text /MERGE:.const=.text ^
     /SECTION:.text,ER ^
     /nologo /LIBPATH:D:\masm32\lib ^
     TOMORIN.obj AIDA64.obj LZ4DEPACK.obj app.res ^
     user32.lib kernel32.lib gdi32.lib winmm.lib shell32.lib
if errorlevel 1 goto :error

del TOMORIN.obj AIDA64.obj LZ4DEPACK.obj app.res 2>nul
echo.
echo Build OK: TOMORIN.exe
goto :eof

:error
echo.
echo Build FAILED.
