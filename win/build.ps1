# Builds CatCursor.exe with the C# compiler that is part of Windows. Run in this folder: powershell -ExecutionPolicy Bypass -File build.ps1
$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"; Set-Location $PSScriptRoot
if (!(Test-Path cat.cso) -or (Get-Item cat.cso).LastWriteTime -lt (Get-Item cat.hlsl).LastWriteTime) { & .\hlsl.ps1 "$PSScriptRoot\cat.hlsl" "$PSScriptRoot\cat.cso" | Select-Object -Last 1 }
& $csc /nologo /unsafe /optimize+ /platform:x64 /target:winexe /win32icon:cat.ico /out:CatCursor.exe /resource:who.txt,who.txt /resource:cat.cso,cat.cso /resource:cat.ico,cat.ico /resource:menu-cats.png,menu-cats.png /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll Cat.cs Paint.cs App.cs
if ($LASTEXITCODE -eq 0) { "built CatCursor.exe {0:n0} bytes" -f (Get-Item CatCursor.exe).Length }
