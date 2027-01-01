@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "SELF=%~f0"
title Make MERGE_ALL.scr (fast merge for an open AutoCAD)

rem ==== setting: 1 = purge the unused block definitions at the end, 0 = leave them ====
set "DOPURGE=1"
rem =====================================================================================

set "PUSHED=0"
set "RC=0"
set "N=0"
set "I=0"

echo.
echo ============================================================
echo   MAKE MERGE_ALL.scr  -  merge all DWGs inside AutoCAD
echo   Your DWG files are not touched. Only MERGE_ALL.scr is written.
echo ============================================================
echo.

set "ARG=%~1"
if not defined ARG set "ARG=%~dp0"
pushd "%ARG%" >nul 2>&1 || pushd "%~dp1" >nul 2>&1 || goto :badfolder
set "PUSHED=1"
set "FB=%CD%"
if not "%FB:~-1%"=="\" set "FB=%FB%\"
set "SCRF=%FB%MERGE_ALL.scr"

for %%F in ("%FB%*.dwg") do call :cnt "%%~fF"
if %N% LSS 1 goto :nofiles

type nul > "%SCRF%" 2>nul || goto :nowrite
call :putblock "::HDR::"
set "PG=0"
if "%DOPURGE%"=="1" set "PG=1"
>>"%SCRF%" echo (setq mg:pg %PG%)
set "FD=%FB:\=/%"
set "FN=%CD%"
for %%I in ("%CD%") do set "FN=%%~nxI"
if not defined FN set "FN=drive"
set "FN=%FN: =_%"
>>"%SCRF%" echo (setq mg:dir "%FD%" mg:fn "%FN%")
echo Files that will be merged:
for %%F in ("%FB%*.dwg") do call :emit "%%~fF"
call :putblock "::FTR::"
>>"%SCRF%" echo.

echo.
echo Written: %SCRF%
echo.
echo ============================================================
echo   NOW, IN AUTOCAD
echo   1. Open AutoCAD (a fresh blank Drawing1 is fine).
echo   2. Drag MERGE_ALL.scr into the drawing window.
echo      (or type SCRIPT, press Enter, pick MERGE_ALL.scr)
echo   3. Wait. It merges everything and SAVES the result as
echo      MERGED_foldername_date_time.dwg in this same folder,
echo      then prints the line "SAVED:" with the full path.
echo ============================================================
echo.
echo Notes: units are locked so nothing is scaled. Each file is placed at its own
echo base point, so every object keeps its exact world coordinates (same result
echo as COPYBASE 0,0,0 then PASTECLIP 0,0,0). No temp files are used. Your DWG
echo files are never changed or overwritten. Run it only in a NEW blank drawing.
echo If a line says WARNING, that file could not be checked - tell me.
goto :bye

:badfolder
echo ERROR: cannot open the folder: %ARG%
set "RC=1"
goto :bye
:nofiles
echo No .dwg files found in: %FB%
set "RC=1"
goto :bye
:nowrite
echo ERROR: cannot write MERGE_ALL.scr in: %FB%
set "RC=1"
goto :bye

:bye
echo.
if "%PUSHED%"=="1" popd
pause
endlocal & exit /b %RC%

:cnt
if /i not "%~x1"==".dwg" exit /b 0
set "NM=%~n1"
if /i "%NM:~0,7%"=="MERGED_" exit /b 0
set /a N+=1
exit /b 0

:emit
if /i not "%~x1"==".dwg" exit /b 0
set "NM=%~n1"
if /i "%NM:~0,7%"=="MERGED_" exit /b 0
set /a I+=1
set "NAME=%~nx1"
call :show
set "Q=%~1"
set "Q=%Q:\=/%"
>>"%SCRF%" echo (mg:ins "%Q%" "%NM%" %I% %N%)
exit /b 0

:show
setlocal EnableDelayedExpansion
echo(  !I!. !NAME!
endlocal
exit /b 0

:putblock
setlocal EnableDelayedExpansion
for /f "usebackq delims=" %%L in (`findstr /b /c:"%~1" "%SELF%"`) do (
  set "LN=%%L"
  >>"%SCRF%" echo(!LN:~7!
)
endlocal
exit /b 0

rem ==== AutoCAD script text (copied into MERGE_ALL.scr). Do not edit. ====
exit /b 0
::HDR::(setq mg:sv nil)
::HDR::(defun mg:s (v x) (if mg:ok (progn (setq mg:sv (cons (cons v (getvar v)) mg:sv)) (setvar v x))))
::HDR::(defun mg:r () (foreach p mg:sv (if (and (cdr p) (/= (car p) "FILEDIA")) (setvar (car p) (cdr p)))) (princ))
::HDR::(defun mg:cnt ( / ss) (setq ss (ssget "_X" '((410 . "Model")))) (if ss (sslength ss) 0))
::HDR::(defun mg:fix (s / i r c) (setq r "" i 0) (repeat (strlen s) (setq i (1+ i) c (substr s i 1) r (strcat r (if (= c "\\") "/" c)))) r)
::HDR::(defun mg:cmd (l) (apply 'command l) (repeat 6 (if (> (getvar "CMDACTIVE") 0) (command))) (princ))
::HDR::(defun mg:pt (p) (strcat (rtos (car p) 2 3) "," (rtos (cadr p) 2 3) "," (rtos (caddr p) 2 3)))
::HDR::(defun mg:me () (mg:fix (strcat (getvar "DWGPREFIX") (getvar "DWGNAME"))))
::HDR::(defun mg:def (f b / e) (mg:cmd (list "_.-INSERT" (strcat b "=" f))) (if (setq e (tblsearch "BLOCK" b)) (cdr (assoc 10 e))))
::HDR::(defun mg:put (b p) (mg:cmd (list "_.-INSERT" (strcat "*" b) p "1" "0")) (strcat "base " (mg:pt p) ", placed at true coordinates"))
::HDR::(defun mg:fall (f) (mg:cmd (list "_.-INSERT" (strcat "*" f) "0,0,0" "1" "0")) "WARNING: base point could not be read - inserted at 0,0,0, check this file")
::HDR::(defun mg:say (i n bn d m) (princ (strcat "\nMERGE [" (itoa i) "/" (itoa n) "] " bn ": +" (itoa d) " objects, " m)) (princ))
::HDR::(defun mg:ins2 (f bn i n / b p n0 m) (setq n0 (mg:cnt) b (strcat "MGB" (itoa i)) p (mg:def f b)) (setq m (if p (mg:put b p) (mg:fall f))) (mg:say i n bn (- (mg:cnt) n0) m))
::HDR::(defun mg:ins (f bn i n) (if mg:ok (if (= (strcase (mg:me)) (strcase f)) (princ (strcat "\nSKIPPED (current drawing): " bn)) (mg:ins2 f bn i n))))
::HDR::(defun mg:done () (princ (strcat "\nMERGE DONE: " (itoa (mg:cnt)) " objects. Extents " (mg:pt (getvar "EXTMIN")) " to " (mg:pt (getvar "EXTMAX")))) (princ))
::HDR::(defun mg:ts ( / s) (setq s (rtos (getvar "CDATE") 2 6)) (strcat (substr s 1 8) "_" (substr s 10 4)))
::HDR::(defun mg:uniq (p / k q) (setq q p k 1) (while (findfile q) (setq k (1+ k) q (strcat (substr p 1 (- (strlen p) 4)) "_" (itoa k) ".dwg"))) q)
::HDR::(defun mg:save ( / p) (setq p (mg:uniq (strcat mg:dir "MERGED_" mg:fn "_" (mg:ts) ".dwg"))) (mg:cmd (list "_.SAVEAS" "2018" p)) (if (findfile p) (princ (strcat "\nSAVED: " p)) (princ (strcat "\nSAVE FAILED - please use SAVEAS yourself. Wanted: " p))) (princ))
::HDR::(defun mg:fin () (if mg:ok (progn (mg:done) (mg:r) (mg:save)) (princ "\nMERGE NOT RUN: open a NEW blank unsaved drawing (acadiso.dwt) and run the script there.")) (setvar "FILEDIA" 1) (princ "\n") (princ))
::HDR::(setq mg:ok (and (= (getvar "DWGTITLED") 0) (= (mg:cnt) 0)))
::HDR::(mg:s "FILEDIA" 0)
::HDR::(mg:s "CMDECHO" 0)
::HDR::(mg:s "ATTREQ" 0)
::HDR::(mg:s "EXPERT" 5)
::HDR::(mg:s "OSMODE" 0)
::HDR::(mg:s "OSNAPCOORD" 1)
::HDR::(mg:s "DYNMODE" 0)
::HDR::(mg:s "PROXYNOTICE" 0)
::HDR::(mg:s "INSUNITS" 0)
::HDR::(mg:s "INSUNITSDEFSOURCE" 0)
::HDR::(mg:s "INSUNITSDEFTARGET" 0)
::HDR::(mg:s "CTAB" "Model")
::HDR::(mg:s "CLAYER" "0")
::HDR::(mg:s "CECOLOR" "BYLAYER")
::HDR::(mg:s "CELTYPE" "BYLAYER")
::HDR::(mg:s "CELWEIGHT" -1)
::HDR::(if mg:ok (mg:cmd (list "_.UCS" "_W")))
::FTR::(if mg:ok (mg:cmd (list "_.ZOOM" "_E")))
::FTR::(if (and mg:ok (= mg:pg 1)) (mg:cmd (list "_.-PURGE" "_B" "*" "_N")))
::FTR::(mg:fin)
