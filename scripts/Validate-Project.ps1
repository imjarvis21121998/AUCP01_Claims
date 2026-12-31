[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath
)
$ErrorActionPreference = 'Stop'

$projectRoot = if ([System.IO.Path]::IsPathRooted($ProjectPath)) { [System.IO.Path]::GetFullPath($ProjectPath) } else { [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $ProjectPath)) }
$projectJsonPath = Join-Path $projectRoot 'project.json'
if (-not (Test-Path -LiteralPath $projectJsonPath -PathType Leaf)) {
    throw "project.json not found at '$projectJsonPath'. Copy your complete Studio 25.10 Windows project into this folder first."
}

try { $project = Get-Content -LiteralPath $projectJsonPath -Raw | ConvertFrom-Json }
catch { throw "project.json is not valid JSON: $($_.Exception.Message)" }
if ([string]::IsNullOrWhiteSpace([string]$project.name)) { throw 'project.json is missing the project name.' }
if ([string]::IsNullOrWhiteSpace([string]$project.main)) { throw 'project.json is missing the main entry point.' }

$mainPath = [System.IO.Path]::GetFullPath((Join-Path $projectRoot ([string]$project.main)))
if (-not $mainPath.StartsWith($projectRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'The main entry point resolves outside the project folder.'
}
if (-not (Test-Path -LiteralPath $mainPath -PathType Leaf)) {
    throw "The main XAML file '$($project.main)' referenced by project.json was not found."
}
if (Test-Path -LiteralPath (Join-Path $projectRoot 'Init.xaml')) {
    throw 'Init.xaml is not supported in a Windows compatibility project. Rename or remove it as appropriate.'
}

Write-Host "Project structure check passed: $($project.name)"
Write-Host "Main entry point: $($project.main)"
Write-Host 'UiPath CLI pack will perform the authoritative Studio project validation and Workflow Analyzer checks.'
