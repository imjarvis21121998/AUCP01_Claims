[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'

$dotnet = Get-Command dotnet -ErrorAction Stop
$dotnetRoot = if ($env:DOTNET_ROOT) { $env:DOTNET_ROOT } else { Split-Path -Parent $dotnet.Source }
$runtimes = & $dotnet.Source --list-runtimes
if ($LASTEXITCODE -ne 0) { throw 'Unable to inspect installed .NET runtimes.' }

if ($runtimes -match '(?m)^Microsoft\.WindowsDesktop\.App 8\.') {
    Write-Host '.NET Windows Desktop Runtime 8 is already installed.'
    exit 0
}

Write-Host 'Windows Desktop Runtime 8 not found. Installing it into the active .NET root...'
$installer = Join-Path ([System.IO.Path]::GetTempPath()) 'dotnet-install.ps1'
Invoke-WebRequest -Uri 'https://dot.net/v1/dotnet-install.ps1' -OutFile $installer
& $installer -Runtime windowsdesktop -Channel 8.0 -InstallDir $dotnetRoot -NoPath
if ($LASTEXITCODE -ne 0) { throw 'Installation of .NET Windows Desktop Runtime 8 failed.' }

$runtimes = & $dotnet.Source --list-runtimes
if ($runtimes -notmatch '(?m)^Microsoft\.WindowsDesktop\.App 8\.') {
    throw 'Windows Desktop Runtime 8 is still not visible to the active dotnet host.'
}
Write-Host '.NET Windows Desktop Runtime 8 is available.'
