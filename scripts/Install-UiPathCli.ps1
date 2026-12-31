[CmdletBinding()]
param(
    [string]$Version = $(if ($env:UIPATH_CLI_VERSION) { $env:UIPATH_CLI_VERSION } else { '25.10.6' })
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^25\.10\.') { throw "Expected a UiPath CLI 25.10.x version; received '$Version'." }

$null = Get-Command dotnet -ErrorAction Stop
Write-Host "Installing UiPath.CLI.Windows $Version..."
& dotnet tool update --global UiPath.CLI.Windows --version $Version
if ($LASTEXITCODE -ne 0) {
    & dotnet tool install --global UiPath.CLI.Windows --version $Version
    if ($LASTEXITCODE -ne 0) { throw "Unable to install UiPath.CLI.Windows $Version." }
}

$toolPath = Join-Path $env:USERPROFILE '.dotnet\tools'
if (-not ($env:PATH -split ';' | Where-Object { $_.TrimEnd('\\') -ieq $toolPath.TrimEnd('\\') })) {
    $env:PATH = "$toolPath;$env:PATH"
}
if ($env:GITHUB_PATH) { Add-Content -Path $env:GITHUB_PATH -Value $toolPath }
if (-not (Get-Command uipcli -ErrorAction SilentlyContinue)) { throw 'uipcli was not found after tool installation.' }
Write-Host "UiPath CLI installed. Tool directory: $toolPath"
