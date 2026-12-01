@echo off
rem K-MOOC AutoNext (Windows app): build script. Needs the .NET SDK.
dotnet build "%~dp0KMOOCAutoNext.csproj" -c Release -o "%~dp0build" || exit /b 1
echo.
echo Built: %~dp0build\KMOOCAutoNext.exe
