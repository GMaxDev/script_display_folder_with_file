@echo off
setlocal EnableExtensions EnableDelayedExpansion
REM === CONFIG ===
set "base=%~dp0"
if "!base:~-1!"=="\" set "base=!base:~0,-1!"
set "removeSystem=0"    REM 1: enlever aussi l'attribut System (-s)

REM --- LISTE TOUS LES DOSSIERS (meme caches) ---
for /F "delims=" %%D in ('dir /b /ad /ah "!base!" 2^>nul') do (
    call :PROCESS_DIR "!base!\%%D" "!base!\%%D"
)

for /F "delims=" %%D in ('dir /b /ad /a-h "!base!" 2^>nul') do (
    if /I not "%%D"=="%~nx0" (
        call :PROCESS_DIR "!base!\%%D" "!base!\%%D"
    )
)

endlocal
exit /b

REM =========================================================
REM  Traite un dossier : cherche tous les fichiers dedans (y compris dans les sous-dossiers)
REM  %1 = dossier a traiter, %2 = dossier racine (pour stopper)
REM =========================================================
:PROCESS_DIR
setlocal EnableDelayedExpansion
set "rootDir=%~1"
set "stopDir=%~2"

REM Cherche au moins UN fichier (visible ou caché) dans l'arborescence du dossier
REM Exclut desktop.ini et thumbs.db ; si removeSystem==0 on ignore les fichiers System
for /F "delims=" %%F in ('dir /b /a-d /s "!rootDir!" 2^>nul') do (
    set "full=%%~fF"
    set "name=%%~nxF"

    REM ignorer desktop.ini et thumbs.db
    if /I "!name!"=="desktop.ini" (
        rem skip
    ) else if /I "!name!"=="thumbs.db" (
        rem skip
    ) else (
        REM récupérer attributs du fichier
        for %%A in ("%%~fF") do set "fattr=%%~aA"
        echo "!fattr!" | find /I "s" >nul
        if !errorlevel!==0 (
            REM fichier SYSTEM trouvé
            if "!removeSystem!"=="1" (
                call :UNHIDE_CHAIN "%%~dpF" "!stopDir!"
                goto :after_file_check
            ) else (
                rem on ignore ce fichier system et continue la recherche
            )
        ) else (
            REM fichier valide trouvé => rendre visible la chaîne jusqu'à stopDir
            call :UNHIDE_CHAIN "%%~dpF" "!stopDir!"
            goto :after_file_check
        )
    )
)
:after_file_check

REM Traite les sous-dossiers CACHES recursivement
for /F "delims=" %%S in ('dir /b /ad /ah "!rootDir!" 2^>nul') do (
    call :PROCESS_DIR "!rootDir!\%%S" "!stopDir!"
)

REM Traite les sous-dossiers VISIBLES recursivement
for /F "delims=" %%S in ('dir /b /ad /a-h "!rootDir!" 2^>nul') do (
    call :PROCESS_DIR "!rootDir!\%%S" "!stopDir!"
)

endlocal
goto :eof

REM =========================================================
REM  Remonte de "dir" jusqu'au dossier racine surveille
REM  et enleve Hidden si present
REM  %1 = chemin actuel, %2 = ou stopper
REM =========================================================
:UNHIDE_CHAIN
set "currentDir=%~1"
set "stopAt=%~2"

REM Enleve le \ final si present
if "!currentDir:~-1!"=="\" set "currentDir=!currentDir:~0,-1!"

:loop_up
REM Normalise le chemin
for %%Q in ("!currentDir!") do set "currentDir=%%~fQ"

REM Enleve Hidden sur ce dossier
call :UNHIDE_ONE "!currentDir!"

REM Stop si on atteint le dossier racine surveille
if /I "!currentDir!"=="%stopAt%" goto :end_chain

REM Stop si on atteint le repertoire de base
if /I "!currentDir!"=="%base%" goto :end_chain

REM Remonte d'un niveau
for %%Q in ("!currentDir!\..") do set "currentDir=%%~fQ"
goto :loop_up

:end_chain
goto :eof

REM =========================================================
REM  Enleve -h (et eventuellement -s) si le dossier est cache
REM  et supprime desktop.ini pour remettre l'icône par défaut
REM =========================================================
:UNHIDE_ONE
set "targetDir=%~1"

REM Normalise
for %%Z in ("!targetDir!") do set "norm=%%~fZ"
set "key=!norm:\=_!"
set "key=!key::=_!"
set "key=!key: =_!"

REM Verifie si deja traite
if defined SEEN_!key! goto :eof
set "SEEN_!key!=1"

REM Verifie si le dossier est cache (attribut contient 'h')
for %%Z in ("!norm!") do set "attr=%%~aZ"
echo "!attr!" | find /I "h" >nul
if !errorlevel!==0 (
    if "%removeSystem%"=="1" (
        attrib -h -s "!norm!" >nul 2>&1
    ) else (
        attrib -h "!norm!" >nul 2>&1
    )

    REM --- supprimer desktop.ini si présent pour remettre icone par défaut ---
    set "iniFile=!norm!\desktop.ini"
    if exist "!iniFile!" (
        attrib -h -s -r "!iniFile!" >nul 2>&1
        del /f /q "!iniFile!" >nul 2>&1
    )

    REM tentative de rafraichissement d'icones (ie4uinit present sous Win10+)
    if exist "%windir%\system32\ie4uinit.exe" (
        "%windir%\system32\ie4uinit.exe" -show >nul 2>&1
    ) else (
        rundll32.exe shell32.dll,SHChangeNotify 0x8000000,0 >nul 2>&1
    )
)
goto :eof
