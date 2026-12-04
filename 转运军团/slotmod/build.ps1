# slotbound-slotmod 构建脚本：使用系统自带 .NET Framework C# 编译器
# powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "未找到 C# 编译器: $csc" }
if (-not (Test-Path (Join-Path $here 'slotbound_lua.dll'))) {
    Copy-Item (Join-Path (Split-Path -Parent $here) '..\xgq-slot\source\native\slotbound_lua.dll') (Join-Path $here 'slotbound_lua.dll')
}
$out = Join-Path $here 'slotmod.exe'
$src = Join-Path $here 'slotmod.cs'
& $csc /nologo /target:winexe /out:$out /platform:anycpu `
    /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll `
    /r:System.Web.Extensions.dll /r:Microsoft.CSharp.dll `
    $src
Write-Host "构建完成: slotmod.exe"
