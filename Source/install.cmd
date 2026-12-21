@echo off
rem Installe l'addon Quest Lantern dans le jeu par une jonction : le jeu lit
rem directement ce dossier, rien n'est copie. Relancer le jeu ensuite
rem (un nouvel addon n'apparait pas avec /reload).
rem Option : dossier AddOns du jeu, sinon celui de WoW Forever ci-dessous.
setlocal
set ADDONS=D:\Jeux\World of Warcraft\_forever_\Interface\AddOns
if not "%~1"=="" set ADDONS=%~1
if exist "%ADDONS%\QuestLantern" (
  echo Deja installe : %ADDONS%\QuestLantern
  exit /b 0
)
set HERE=%~dp0
mklink /J "%ADDONS%\QuestLantern" "%HERE:~0,-1%"
