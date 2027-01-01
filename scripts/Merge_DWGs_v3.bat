@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "SELF=%~f0"
title Merge DWG files v3 - keeps coordinates

rem ==================== OPTIONAL SETTINGS ====================
rem ACCORE = full path to accoreconsole.exe. Leave empty to auto-find it.
rem   Example: set "ACCORE=C:\Program Files\Autodesk\AutoCAD 2024\accoreconsole.exe"
set "ACCORE="
rem FINALUNITS = unit code to stamp on the merged file (INSUNITS). Empty = leave as "unitless".
rem   Does NOT move or scale anything. 4 = millimeters, 6 = meters, 1 = inches.
set "FINALUNITS="
rem KEEPTEMP = 1 keeps the temp work folder for troubleshooting.
set "KEEPTEMP=0"
rem ============================================================

set "ANYFAIL=0"
set "PUSHED=0"
set "RC=0"
set "WORK="
set "GOOD="
set "HAVEPS=0"
set "ORDER=1 3 2 4 5 6"
set "N=0"
set "NOK=0"

echo.
echo ============================================================
echo   MERGE ALL DWG FILES IN A FOLDER INTO ONE DWG
echo   Your DWG files are only READ. Nothing is moved or deleted.
echo ============================================================
echo.

rem ---- 1. which folder? (dropped folder, else the folder of this .bat) ----
set "ARG=%~1"
if not defined ARG set "ARG=%~dp0"
pushd "%ARG%" >nul 2>&1 || pushd "%~dp1" >nul 2>&1 || goto :badfolder
set "PUSHED=1"
set "FB=%CD%"
if not "%FB:~-1%"=="\" set "FB=%FB%\"
set "FNAME="
for %%I in ("%CD%") do set "FNAME=%%~nxI"
if not defined FNAME set "FNAME=%CD:~0,1%_drive"
set "FNAME=%FNAME: =_%"

set "LOG=%FB%merge_log.txt"
set "CLOG=%FB%merge_console_log.txt"
(echo DWG merge log) > "%LOG%" 2>nul || goto :nowrite

(echo AutoCAD Core Console output log) > "%CLOG%" 2>nul
call :mkstamp
set "MSG=Run time stamp : %STAMP%"
call :say
set "MSG=Folder         : %FB%"
call :say
set "MSG=Console log    : %CLOG%"
call :say
powershell -NoProfile -Command "exit 0" >nul 2>&1 && set "HAVEPS=1"

rem ---- 2. find AutoCAD Core Console ----
if defined ACCORE if not exist "%ACCORE%" goto :badaccore
if not defined ACCORE call :findcore
if not defined ACCORE goto :noacad
set "MSG=Core Console   : %ACCORE%"
call :say
if not "%ACCORE:2026=%"=="%ACCORE%" set "ORDER=3 1 4 2 5 6"
if not "%ACCORE:2027=%"=="%ACCORE%" set "ORDER=3 1 4 2 5 6"

rem ---- 3. list the DWG files (skips earlier MERGED_ results) ----
for %%F in ("%FB%*.dwg") do call :addfile "%%~fF"
if %N% LSS 1 goto :nofiles
set "MSG=DWG files found: %N%"
call :say
set "MSG= "
call :say

rem ---- 4. temp work folder (copies only) ----
call :trywork "%TEMP%\dwgmerge"
if not defined WORK call :trywork "%PUBLIC%\dwgmerge"
if not defined WORK call :trywork "%SystemDrive%\dwgmerge"
if not defined WORK goto :nowork
set "WORKF=%WORK:\=/%"
call :mkhdr

rem ---- 5. PASS 1: prepare a temp copy of each file (INSBASE 0,0,0, unitless) ----
set "MSG=PASS 1 of 2: preparing temp copies (this can take a minute per file, please wait)"
call :say
set /a K=0
:p1loop
set /a K+=1
if %K% GTR %N% goto :p1done
call :prep %K%
goto :p1loop
:p1done
if %NOK% LSS 1 goto :nothingok

rem ---- 6. PASS 2: build the merged drawing ----
set "MSG= "
call :say
set "MSG=PASS 2 of 2: merging %NOK% file(s) into one drawing"
call :say
call :domaster
if not defined GOTM goto :masterfail
call :readsteps
set "CNTOK=0"
set "EXTOK=0"
findstr /b /c:"CNT=OK" "%WORK%\final.txt" >nul 2>&1 && set "CNTOK=1"
findstr /b /c:"EXT=OK" "%WORK%\final.txt" >nul 2>&1 && set "EXTOK=1"
set /a J=0
:chkloop
set /a J+=1
if %J% GTR %NOK% goto :chkdone
call :chk %J%
goto :chkloop
:chkdone

rem ---- 7. write the output file ----
set "OUT=%FB%MERGED_%FNAME%_%STAMP%.dwg"
set /a U=1
:uniq
if not exist "%OUT%" goto :uniqdone
set /a U+=1
set "OUT=%FB%MERGED_%FNAME%_%STAMP%_%U%.dwg"
goto :uniq
:uniqdone
copy /b "%WORK%\master.dwg" "%OUT%" >nul 2>&1 || goto :outfail
if not exist "%OUT%" goto :outfail

rem ---- 8. report ----
set "MSG= "
call :say
set "MSG=RESULT PER FILE"
call :say
set /a K=0
:sumloop
set /a K+=1
if %K% GTR %N% goto :sumdone
call :sumline %K%
goto :sumloop
:sumdone
set "MSG= "
call :say
set "MSG=VERIFICATION (coordinates)"
call :say
for /f "usebackq delims=" %%a in ("%WORK%\final.txt") do call :sayval "%%a"
set "MSG= "
call :say
if "%CNTOK%"=="1" if "%EXTOK%"=="1" goto :verified
set "MSG=CHECK NEEDED: the entity count or the extents of the merged file do not match the sources."
call :say
set "MSG=Do NOT use it before comparing points with the ID command. See merge_log.txt."
call :say
set "ANYFAIL=1"
goto :finish
:verified
set "MSG=VERIFIED: entity count and extents of the merged file equal the sources (no shift)."
call :say
:finish
set "MSG= "
call :say
set "MSG=Files merged : %NOK% of %N%"
call :say
set "MSG=Output file : %OUT%"
call :say
set "MSG=Log file    : %LOG%"
call :say
set "MSG=Console log : %CLOG%"
call :say
if "%ANYFAIL%"=="0" goto :cleanup
set "MSG=Some files FAILED or need checking. AutoCAD messages are in: %CLOG%"
call :say
set "RC=1"
goto :cleanup

rem ==================== error exits ====================
:badfolder
echo.
echo ERROR: cannot open that folder:  %ARG%
set "RC=1"
goto :bye
:nowrite
echo.
echo ERROR: cannot write in this folder, so nothing was done:
echo   %FB%
echo Copy the DWG files to a normal folder (for example on the Desktop) and try again.
set "RC=1"
goto :bye
:badaccore
set "MSG=ERROR: the ACCORE path at the top of this file does not exist:  %ACCORE%"
call :say
set "RC=1"
goto :cleanup
:noacad
set "MSG=ERROR: AutoCAD is needed. accoreconsole.exe was not found."
call :say
set "MSG=Install AutoCAD (or Plant 3D / Civil 3D 2018 or newer) on this PC, or open this file in Notepad and set ACCORE= to the full path of accoreconsole.exe."
call :say
set "RC=1"
goto :cleanup
:nofiles
set "MSG=No .dwg files found in this folder (earlier MERGED_ files are ignored)."
call :say
set "RC=1"
goto :cleanup
:nowork
set "MSG=ERROR: could not create a temp work folder."
call :say
set "RC=1"
goto :cleanup
:nothingok
set "MSG=ERROR: no file could be prepared, so nothing was merged."
call :say
set "MSG=AutoCAD messages are in: %CLOG%"
call :say
set "RC=1"
goto :cleanup
:masterfail
set "MSG=ERROR: the merge step failed in AutoCAD. No merged file was written."
call :say
call :why
set "MSG=AutoCAD messages are in: %CLOG%"
call :say
set "RC=1"
goto :cleanup
:outfail
set "MSG=ERROR: could not write the merged file into this folder."
call :say
set "RC=1"
goto :cleanup

:cleanup
if not defined WORK goto :bye
if "%KEEPTEMP%"=="1" goto :bye
if "%WORK:run_=%"=="%WORK%" goto :bye
cd /d "%SystemDrive%\" >nul 2>&1
rd /s /q "%WORK%" >nul 2>&1
if defined WROOT rd "%WROOT%" >nul 2>&1
:bye
echo.
if "%PUSHED%"=="1" popd
pause
endlocal & exit /b %RC%

rem ==================== subroutines ====================

:say
setlocal EnableDelayedExpansion
echo(!MSG!
>>"%LOG%" echo(!MSG!
endlocal
exit /b 0

:sayval
set "MSG=  %~1"
call :say
exit /b 0

:mkstamp
set "STAMP="
set "IDATE="
for /f "tokens=3" %%a in ('reg query "HKCU\Control Panel\International" /v iDate 2^>nul ^| find "iDate"') do set "IDATE=%%a"
if not defined IDATE goto :stamp_ps
set "DS=%DATE:* =%"
for /f "tokens=1-3 delims=/.- " %%a in ("%DS%") do call :stamp_parts %%a %%b %%c
if defined STAMP exit /b 0
:stamp_ps
for /f "delims=" %%T in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmm" 2^>nul') do set "STAMP=%%T"
if defined STAMP exit /b 0
set "STAMP=run%RANDOM%"
exit /b 0

:stamp_parts
set "MO="
set "DA="
set "YR="
if "%IDATE%"=="0" set "MO=%~1" & set "DA=%~2" & set "YR=%~3"
if "%IDATE%"=="1" set "DA=%~1" & set "MO=%~2" & set "YR=%~3"
if "%IDATE%"=="2" set "YR=%~1" & set "MO=%~2" & set "DA=%~3"
if not defined YR exit /b 0
if not defined MO exit /b 0
if not defined DA exit /b 0
set "MO=0%MO%"
set "MO=%MO:~-2%"
set "DA=0%DA%"
set "DA=%DA:~-2%"
if "%YR:~3,1%"=="" exit /b 0
if not "%YR:~4,1%"=="" exit /b 0
set "TM=%TIME: =0%"
set "STAMP=%YR%%MO%%DA%_%TM:~0,2%%TM:~3,2%"
exit /b 0

:findcore
set "PF=%ProgramW6432%"
if not defined PF set "PF=%ProgramFiles%"
for /d %%D in ("%PF%\Autodesk\AutoCAD *") do if exist "%%~fD\accoreconsole.exe" set "ACCORE=%%~fD\accoreconsole.exe"
if defined ACCORE exit /b 0
for /f "delims=" %%A in ('where accoreconsole.exe 2^>nul') do if not defined ACCORE set "ACCORE=%%A"
exit /b 0

:addfile
if /i not "%~x1"==".dwg" exit /b 0
set "NM=%~n1"
if /i "%NM:~0,7%"=="MERGED_" goto :add_skip
set /a N+=1
set "FULL_%N%=%~1"
set "SRC_%N%=%~nx1"
exit /b 0
:add_skip
set "MSG=Skipped (earlier merged result): %~nx1"
call :say
exit /b 0

:trywork
set "TW=%~1\run_%RANDOM%%RANDOM%"
mkdir "%TW%" >nul 2>&1
if not exist "%TW%\" exit /b 1
for %%I in ("%TW%") do set "TW=%%~sI"
set "T2=%TW: =%"
if not "%T2%"=="%TW%" goto :tw_bad
set "T2=%TW:(=%"
if not "%T2%"=="%TW%" goto :tw_bad
set "T2=%TW:)=%"
if not "%T2%"=="%TW%" goto :tw_bad
set "T2=%TW:&=%"
if not "%T2%"=="%TW%" goto :tw_bad
set "T2=%TW:^=%"
if not "%T2%"=="%TW%" goto :tw_bad
set "T2=%TW:!=%"
if not "%T2%"=="%TW%" goto :tw_bad
set "WORK=%TW%"
set "WROOT=%~1"
exit /b 0
:tw_bad
rd /s /q "%TW%" >nul 2>&1
exit /b 1

:mkhdr
set "HDR=%WORK%\hdr.scr"
setlocal EnableDelayedExpansion
type nul > "%HDR%"
for /f "usebackq delims=" %%L in (`findstr /b /c:"::SCR::" "%SELF%"`) do (
  set "LN=%%L"
  >>"%HDR%" echo(!LN:~7!
)
endlocal
exit /b 0

:prep
set "IX=%~1"
set "KK=00%IX%"
set "KK=%KK:~-3%"
call set "SRC=%%SRC_%IX%%%"
call set "FULL=%%FULL_%IX%%%"
set "DST=%WORK%\dmz_%KK%.dwg"
set "NMD=dmz_%KK%.dwg"
set "CONV="
set "RES=%WORK%\r%KK%.txt"
set "MSG=[%IX%/%N%] %SRC%"
call :say
copy /y "%FULL%" "%DST%" >nul 2>&1 || goto :prep_copyfail
attrib -r "%DST%" >nul 2>&1
set "SCR=%WORK%\p%KK%.scr"
copy /y "%HDR%" "%SCR%" >nul
call :body1
set "SCRR=%WORK%\q%KK%.scr"
copy /y "%HDR%" "%SCRR%" >nul
>>"%SCRR%" echo _.RECOVER
>>"%SCRR%" echo %DST%
type "%HDR%" >> "%SCRR%"
call :body1r
set "GOTRES="
set "LASTWHY="
for %%A in (%ORDER%) do call :tryatt %%A
if not defined GOTRES goto :prep_failed0
set /a NOK+=1
set "OK_%NOK%=%IX%"
set "ST_%IX%=PEND"
set "MSG=      %NT%"
call :say
set "MSG=      (AutoCAD run mode %GOOD%)"
call :clog
exit /b 0
:prep_copyfail
set "ST_%IX%=FAIL"
set "NT_%IX%=could not copy the file to the temp folder"
goto :prep_failed
:prep_failed0
set "ST_%IX%=FAIL"
set "NT_%IX%=AutoCAD could not process this file - see the console log"
if "%LASTWHY%"=="notopen" set "NT_%IX%=AutoCAD ran the script but did not open this file (damaged, or a newer/unsupported DWG?)"
if "%LASTWHY%"=="nosave" set "NT_%IX%=AutoCAD could not save the prepared copy"
if "%LASTWHY%"=="nores" set "NT_%IX%=AutoCAD did not run the script or could not open the file - see the console log"
:prep_failed
set "ANYFAIL=1"
call set "MSG=      FAIL: %%NT_%IX%%%"
call :say
set "MSG=      (AutoCAD messages for this file are in merge_console_log.txt)"
call :say
call :why
type "%SCR%" >> "%CLOG%" 2>nul
exit /b 0

:body1
>>"%SCR%" echo _.ZOOM
>>"%SCR%" echo _E
>>"%SCR%" echo _.QSAVE
>>"%SCR%" echo (dm:w "%WORKF%/r%KK%.txt" "%NMD%")
>>"%SCR%" echo _.QUIT
>>"%SCR%" echo _Y
>>"%SCR%" echo.
exit /b 0
:body1r
>>"%SCRR%" echo _.ZOOM
>>"%SCRR%" echo _E
>>"%SCRR%" echo _.QSAVE
>>"%SCRR%" echo (dm:w "%WORKF%/r%KK%.txt" "%NMD%")
>>"%SCRR%" echo _.QUIT
>>"%SCRR%" echo _Y
>>"%SCRR%" echo.
exit /b 0

:tryatt
if defined GOTRES exit /b 0
set "A=%~1"
set "OUTF=%WORK%\o%KK%_%A%.log"
set "SCRUSE=%SCR%"
if "%A%"=="5" set "SCRUSE=%SCRR%"
if "%A%"=="6" set "SCRUSE=%SCRR%"
if exist "%RES%" del "%RES%" >nul 2>&1
call :runacc
call :applog "%IX%" "%SRC%"
set "DBM="
if exist "%RES%" for /f "usebackq tokens=1-8 delims=() " %%a in ("%RES%") do call :savevals %%a %%b %%c %%d %%e %%f %%g %%h
if not defined DBM goto :ta_nores
if "%DBM%"=="-1" goto :ta_notopen
if not "%DBM%"=="0" goto :ta_nosave
set "GOTRES=1"
set "GOOD=%A%"
call :setorder
exit /b 0
:ta_nores
set "LASTWHY=nores"
goto :ta_log
:ta_notopen
set "LASTWHY=notopen"
goto :ta_log
:ta_nosave
set "LASTWHY=nosave"
:ta_log
set "MSG=attempt %A%: no usable result (%LASTWHY%)"
call :clog
exit /b 0

:runacc
pushd "%WORK%" >nul 2>&1
if "%A%"=="1" "%ACCORE%" /i "%DST%" /s "%SCRUSE%" /l en-US <nul >"%OUTF%" 2>&1
if "%A%"=="2" "%ACCORE%" /i "%DST%" /s "%SCRUSE%" <nul >"%OUTF%" 2>&1
if "%A%"=="3" "%ACCORE%" /i "%DST%" /l en-US <"%SCRUSE%" >"%OUTF%" 2>&1
if "%A%"=="4" "%ACCORE%" /i "%DST%" <"%SCRUSE%" >"%OUTF%" 2>&1
if "%A%"=="5" "%ACCORE%" /l en-US <"%SCRUSE%" >"%OUTF%" 2>&1
if "%A%"=="6" "%ACCORE%" /s "%SCRUSE%" /l en-US <nul >"%OUTF%" 2>&1
popd
exit /b 0

:applog
set "MSG==== file %~1: %~2 | attempt %A% | %ACCORE% ==="
call :clog
set "CONV=%WORK%\conv.txt"
if exist "%CONV%" del "%CONV%" >nul 2>&1
if not exist "%OUTF%" goto :al_none
if "%HAVEPS%"=="1" goto :al_ps
type "%OUTF%" | more > "%CONV%" 2>nul
goto :al_done
:al_ps
set "DMZ_A=%OUTF%"
set "DMZ_B=%CONV%"
powershell -NoProfile -Command "Get-Content -LiteralPath $env:DMZ_A | ForEach-Object { $_.Replace([string][char]0,'') } | Out-File -LiteralPath $env:DMZ_B -Encoding ascii" >nul 2>&1
:al_done
if not exist "%CONV%" copy /y "%OUTF%" "%CONV%" >nul 2>&1
type "%CONV%" >> "%CLOG%" 2>nul
findstr /c:"DMZ-SCRIPT-STARTED" "%CONV%" >nul 2>&1 && set "MSG=(marker found: the script did start)"
findstr /c:"DMZ-SCRIPT-STARTED" "%CONV%" >nul 2>&1 || set "MSG=(marker NOT found: the script may not have started, or the log could not be converted)"
call :clog
exit /b 0
:al_none
set "MSG=(AutoCAD wrote no output at all - it may not have started)"
call :clog
exit /b 0

:clog
setlocal EnableDelayedExpansion
>>"%CLOG%" echo(!MSG!
endlocal
exit /b 0

:setorder
set "NEWO=%GOOD%"
for %%X in (1 2 3 4 5 6) do call :addord %%X
set "ORDER=%NEWO%"
exit /b 0
:addord
if "%~1"=="%GOOD%" exit /b 0
set "NEWO=%NEWO% %~1"
exit /b 0

:why
if not exist "%CONV%" exit /b 0
findstr /i /c:"error" /c:"invalid" /c:"unknown command" /c:"cannot" /c:"unable" /c:"fail" /c:"not found" /c:"denied" /c:"licen" /c:"corrupt" /c:"version" "%CONV%" > "%WORK%\why0.txt" 2>nul
findstr /v /r /c:"[&|<>^]" "%WORK%\why0.txt" > "%WORK%\why.txt" 2>nul
for %%S in ("%WORK%\why.txt") do if %%~zS GTR 0 goto :why_show
exit /b 0
:why_show
echo       AutoCAD said (filtered):
type "%WORK%\why.txt"
>>"%LOG%" echo       AutoCAD said (filtered):
type "%WORK%\why.txt" >> "%LOG%"
exit /b 0

:savevals
set "DBM=%~1"
set "CNT_%IX%=%~2"
set "NT=entities=%~2  min=%~3,%~4,%~5  max=%~6,%~7,%~8"
set "NT_%IX%=%NT%"
exit /b 0

:domaster
set "BI=%OK_1%"
set "KB=00%BI%"
set "KB=%KB:~-3%"
copy /y "%WORK%\dmz_%KB%.dwg" "%WORK%\master.dwg" >nul 2>&1
attrib -r "%WORK%\master.dwg" >nul 2>&1
set "MS=%WORK%\master.scr"
copy /y "%HDR%" "%MS%" >nul
>>"%MS%" echo _.SETVAR CLAYER 0
>>"%MS%" echo _.SETVAR CECOLOR BYLAYER
>>"%MS%" echo _.SETVAR CELTYPE BYLAYER
>>"%MS%" echo _.SETVAR CELWEIGHT -1
>>"%MS%" echo (dm:st "%WORKF%/steps.txt")
>>"%MS%" echo (setq dm:L nil)
set /a J=0
:mloop
set /a J+=1
if %J% GTR %NOK% goto :mdone
call :mline %J%
goto :mloop
:mdone
>>"%MS%" echo (dm:cmd (list "_.-PURGE" "_B" "DMZ_*" "_N"))
if defined FINALUNITS >>"%MS%" echo _.SETVAR INSUNITS %FINALUNITS%
>>"%MS%" echo _.ZOOM
>>"%MS%" echo _E
>>"%MS%" echo _.QSAVE
>>"%MS%" echo (dm:fin "%WORKF%/final.txt")
>>"%MS%" echo _.QUIT
>>"%MS%" echo _Y
>>"%MS%" echo.
set "GOTM="
set "IX=0"
set "SRC=(merge step)"
set "DST=%WORK%\master.dwg"
set "SCRUSE=%MS%"
for %%A in (%ORDER%) do call :trym %%A
exit /b 0

:trym
if defined GOTM exit /b 0
if "%~1"=="5" exit /b 0
if "%~1"=="6" exit /b 0
set "A=%~1"
copy /y "%WORK%\dmz_%KB%.dwg" "%DST%" >nul 2>&1
attrib -r "%DST%" >nul 2>&1
if exist "%WORK%\steps.txt" del "%WORK%\steps.txt" >nul 2>&1
if exist "%WORK%\final.txt" del "%WORK%\final.txt" >nul 2>&1
set "OUTF=%WORK%\om_%A%.log"
call :runacc
call :applog "merge" "master.dwg"
if not exist "%WORK%\final.txt" exit /b 0
findstr /b /c:"SAVED=OK" "%WORK%\final.txt" >nul 2>&1 || exit /b 0
set "GOTM=1"
exit /b 0

:mline
set "JJ=%~1"
call set "SK=%%OK_%JJ%%%"
set "KJ=00%SK%"
set "KJ=%KJ:~-3%"
>>"%MS%" echo (setq dm:L (append dm:L (list "%WORKF%/r%KJ%.txt")))
if %JJ% EQU 1 exit /b 0
>>"%MS%" echo (dm:ins "%WORKF%/dmz_%KJ%.dwg")
>>"%MS%" echo (dm:st "%WORKF%/steps.txt")
exit /b 0

:readsteps
set /a SI=-1
if not exist "%WORK%\steps.txt" exit /b 0
for /f "usebackq delims=" %%a in ("%WORK%\steps.txt") do call :stepline %%a
exit /b 0
:stepline
set /a SI+=1
set "STEP_%SI%=%~1"
exit /b 0

:chk
set "JJ=%~1"
call set "SK=%%OK_%JJ%%%"
call set "CC=%%CNT_%SK%%%"
set /a JM=JJ-1
set "SN="
call set "SN=%%STEP_%JM%%%"
if not defined SN goto :chk_missing
if %JJ% EQU 1 goto :chk_base
set /a JP=JJ-2
call set "SP=%%STEP_%JP%%%"
set /a ADDED=SN-SP
goto :chk_cmp
:chk_base
set /a ADDED=SN
:chk_cmp
if not "%ADDED%"=="%CC%" goto :chk_bad
set "ST_%SK%=OK"
exit /b 0
:chk_bad
set "ST_%SK%=WARN"
call set "NT_%SK%=%%NT_%SK%%% | WARNING: file has %CC% entities but %ADDED% were added - compare extents"
set "ANYFAIL=1"
exit /b 0
:chk_missing
set "ST_%SK%=FAIL"
set "NT_%SK%=not added: the merge step stopped before this file"
set "ANYFAIL=1"
exit /b 0

:sumline
set "IX=%~1"
call set "SRC=%%SRC_%IX%%%"
call set "CODE=%%ST_%IX%%%"
call set "NOTE=%%NT_%IX%%%"
if not defined CODE set "CODE=FAIL"
if "%CODE%"=="PEND" set "CODE=FAIL"
set "CODE=%CODE%    "
set "MSG=  %CODE:~0,4%  %SRC%"
call :say
if defined NOTE set "MSG=        %NOTE%"
if defined NOTE call :say
exit /b 0

rem ======== AutoCAD script header (copied to the .scr files). Do not edit. ========
exit /b 0
::SCR::(princ "\nDMZ-SCRIPT-STARTED\n")
::SCR::_.SETVAR FILEDIA 0
::SCR::_.SETVAR CMDDIA 0
::SCR::_.SETVAR ATTREQ 0
::SCR::_.SETVAR ATTDIA 0
::SCR::_.SETVAR EXPERT 5
::SCR::_.SETVAR OSMODE 0
::SCR::_.SETVAR OSNAPCOORD 1
::SCR::_.SETVAR PROXYNOTICE 0
::SCR::_.SETVAR CTAB Model
::SCR::_.UCS
::SCR::_W
::SCR::_.SETVAR INSUNITS 0
::SCR::_.SETVAR INSUNITSDEFSOURCE 0
::SCR::_.SETVAR INSUNITSDEFTARGET 0
::SCR::_.SETVAR INSBASE 0,0,0
::SCR::_.SETVAR PINSBASE 0,0,0
::SCR::(defun dm:n ( / ss) (setq ss (ssget "_X" '((410 . "Model")))) (if ss (sslength ss) 0))
::SCR::(defun dm:f (x) (rtos x 2 6))
::SCR::(defun dm:v (p) (strcat (dm:f (car p)) " " (dm:f (cadr p)) " " (dm:f (caddr p))))
::SCR::(defun dm:wl (f s m / h) (if (setq h (open f m)) (progn (write-line s h) (close h))) (princ))
::SCR::(defun dm:dbm (nm) (if (= (strcase (getvar "DWGNAME")) (strcase nm)) (getvar "DBMOD") -1))
::SCR::(defun dm:w (f nm) (dm:wl f (strcat "(" (itoa (dm:dbm nm)) " " (itoa (dm:n)) " " (dm:v (getvar "EXTMIN")) " " (dm:v (getvar "EXTMAX")) ")") "w"))
::SCR::(defun dm:st (f) (dm:wl f (itoa (dm:n)) "a"))
::SCR::(defun dm:cmd (l) (apply 'command l) (repeat 6 (if (> (getvar "CMDACTIVE") 0) (command))) (princ))
::SCR::(defun dm:ins (f) (dm:cmd (list "_.-INSERT" (strcat "*" f) "0,0,0" "1" "0")))
::SCR::(defun dm:lo (a b) (if a (mapcar 'min a b) b))
::SCR::(defun dm:hi (a b) (if a (mapcar 'max a b) b))
::SCR::(defun dm:rd (f / h l) (if (setq h (open f "r")) (progn (setq l (read (read-line h))) (close h))) l)
::SCR::(defun dm:ad2 (l) (setq dm:lo1 (dm:lo dm:lo1 (list (nth 2 l) (nth 3 l) (nth 4 l)))) (setq dm:hi1 (dm:hi dm:hi1 (list (nth 5 l) (nth 6 l) (nth 7 l)))))
::SCR::(defun dm:ad (l) (if l (progn (setq dm:s (+ dm:s (cadr l))) (if (> (cadr l) 0) (dm:ad2 l)))))
::SCR::(defun dm:eq (a b / ok) (setq ok T) (mapcar '(lambda (x y) (if (> (abs (- x y)) 0.001) (setq ok nil))) a b) ok)
::SCR::(defun dm:ok (c) (if c "OK" "BAD"))
::SCR::(defun dm:ex () (cond ((null dm:lo1) "NONE") ((and (dm:eq dm:lo1 (getvar "EXTMIN")) (dm:eq dm:hi1 (getvar "EXTMAX"))) "OK") (T "BAD")))
::SCR::(defun dm:fin5 (o) (dm:wl o (strcat "OUTMIN=" (dm:v (getvar "EXTMIN"))) "a") (dm:wl o (strcat "OUTMAX=" (dm:v (getvar "EXTMAX"))) "a"))
::SCR::(defun dm:fin4 (o) (dm:wl o (strcat "SRCMIN=" (if dm:lo1 (dm:v dm:lo1) "none")) "a") (dm:wl o (strcat "SRCMAX=" (if dm:hi1 (dm:v dm:hi1) "none")) "a") (dm:fin5 o))
::SCR::(defun dm:fin3 (o) (dm:wl o (strcat "EXT=" (dm:ex)) "a") (dm:wl o (strcat "SAVED=" (dm:ok (= (dm:dbm "master.dwg") 0))) "a") (dm:fin4 o))
::SCR::(defun dm:fin2 (o) (dm:wl o (strcat "CNT=" (dm:ok (= (dm:n) dm:s)) " master=" (itoa (dm:n)) " expected=" (itoa dm:s)) "w") (dm:fin3 o))
::SCR::(defun dm:fin (o) (setq dm:s 0 dm:lo1 nil dm:hi1 nil) (foreach f dm:L (dm:ad (dm:rd f))) (dm:fin2 o) (princ))
::SCR::(princ "\nDMZ-DEFS-LOADED\n")
