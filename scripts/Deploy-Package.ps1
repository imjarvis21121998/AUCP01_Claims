[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PackagePath
)
$ErrorActionPreference = 'Stop'
$required = @(
    'UIPATH_ORGANIZATION', 'UIPATH_TENANT', 'UIPATH_CLIENT_ID', 'UIPATH_CLIENT_SECRET',
    'UIPATH_FOLDER_NAME', 'UIPATH_PROCESS_NAME'
)
foreach ($name in $required) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) { throw "Missing environment variable: $name" }
}
if (-not $env:UIPATH_ORCHESTRATOR_URL) { $env:UIPATH_ORCHESTRATOR_URL = 'https://cloud.uipath.com/' }
if (-not $env:UIPATH_ENTRY_POINT) { $env:UIPATH_ENTRY_POINT = 'Main.xaml' }
$packageFullPath = if ([System.IO.Path]::IsPathRooted($PackagePath)) { [System.IO.Path]::GetFullPath($PackagePath) } else { [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $PackagePath)) }
if (-not (Test-Path -LiteralPath $packageFullPath -PathType Leaf)) { throw "Package not found: $packageFullPath" }
if ([IO.Path]::GetExtension($packageFullPath) -ne '.nupkg') { throw 'PackagePath must point to a .nupkg file.' }
$cli = Get-Command uipcli -ErrorAction Stop

# Pass every argument as a separate value. This avoids PowerShell expanding special
# characters in the Client Secret (for example, $) and avoids writing it to logs.
$argsList = @(
    'package', 'deploy',
    $packageFullPath,
    $env:UIPATH_ORCHESTRATOR_URL,
    $env:UIPATH_TENANT,
    '-A', $env:UIPATH_ORGANIZATION,
    '-I', $env:UIPATH_CLIENT_ID,
    '-S', $env:UIPATH_CLIENT_SECRET,
    '-o', $env:UIPATH_FOLDER_NAME,
    '--entryPointsPath', $env:UIPATH_ENTRY_POINT,
    '--processName', $env:UIPATH_PROCESS_NAME,
    '--traceLevel', 'Information'
)
Write-Host "Deploying package '$([IO.Path]::GetFileName($packageFullPath))' to folder '$($env:UIPATH_FOLDER_NAME)'..."
& $cli.Source @argsList
if ($LASTEXITCODE -ne 0) { throw "UiPath CLI deployment failed with exit code $LASTEXITCODE." }
Write-Host "Deployment command completed for process '$($env:UIPATH_PROCESS_NAME)' in '$($env:UIPATH_FOLDER_NAME)'."
