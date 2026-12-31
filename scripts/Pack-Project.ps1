[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+([-.][0-9A-Za-z.-]+)?$')]
    [string]$PackageVersion,
    [string]$OutputPath = 'artifacts'
)
$ErrorActionPreference = 'Stop'

& "$PSScriptRoot/Validate-Project.ps1" -ProjectPath $ProjectPath
$projectRoot = if ([System.IO.Path]::IsPathRooted($ProjectPath)) { [System.IO.Path]::GetFullPath($ProjectPath) } else { [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $ProjectPath)) }
$projectJson = Join-Path $projectRoot 'project.json'
$outputFullPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $OutputPath))
if (Test-Path $outputFullPath) { Remove-Item -LiteralPath $outputFullPath -Recurse -Force }
New-Item -ItemType Directory -Path $outputFullPath -Force | Out-Null

$cli = Get-Command uipcli -ErrorAction Stop
$argsList = @(
    'package', 'pack', $projectJson,
    '-o', $outputFullPath,
    '-v', $PackageVersion,
    '--traceLevel', 'Information'
)
if ($env:GITHUB_SERVER_URL -and $env:GITHUB_REPOSITORY) {
    $argsList += @('--repositoryUrl', "$($env:GITHUB_SERVER_URL)/$($env:GITHUB_REPOSITORY)")
}
$sourceCommit = if ($env:UIPATH_SOURCE_COMMIT) { $env:UIPATH_SOURCE_COMMIT } else { $env:GITHUB_SHA }
$sourceBranch = if ($env:UIPATH_SOURCE_BRANCH) { $env:UIPATH_SOURCE_BRANCH } else { $env:GITHUB_REF_NAME }
if ($sourceCommit) { $argsList += @('--repositoryCommit', $sourceCommit) }
if ($sourceBranch) { $argsList += @('--repositoryBranch', $sourceBranch) }
$argsList += @('--repositoryType', 'git', '--releaseNotes', "GitHub Actions build $PackageVersion")

Write-Host "Packing '$($projectRoot)' as version $PackageVersion..."
& $cli.Source @argsList
if ($LASTEXITCODE -ne 0) { throw "UiPath CLI pack failed with exit code $LASTEXITCODE." }

$packages = @(Get-ChildItem -LiteralPath $outputFullPath -Filter '*.nupkg' -File)
if ($packages.Count -ne 1) {
    throw "Expected exactly one .nupkg in '$outputFullPath', found $($packages.Count). Review the project output and packaging configuration."
}
$package = $packages[0]
$hash = (Get-FileHash -LiteralPath $package.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
$manifest = [ordered]@{
    projectName = [string](Get-Content -LiteralPath $projectJson -Raw | ConvertFrom-Json).name
    packageFile = $package.Name
    packageVersion = $PackageVersion
    sha256 = $hash
    repository = $env:GITHUB_REPOSITORY
    commit = $sourceCommit
    branch = $sourceBranch
    runId = $env:GITHUB_RUN_ID
    runNumber = $env:GITHUB_RUN_NUMBER
    createdUtc = [DateTime]::UtcNow.ToString('o')
}
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $outputFullPath 'artifact-manifest.json') -Encoding utf8

Write-Host "Package created: $($package.Name)"
Write-Host "SHA-256: $hash"
if ($env:GITHUB_STEP_SUMMARY) {
    @"
## UiPath package build completed
- Project: $($manifest.projectName)
- Package: $($package.Name)
- Version: $PackageVersion
- Commit: $sourceCommit
- **Build Run ID:** $($env:GITHUB_RUN_ID)
- SHA-256: $hash

Use this Build Run ID in the `UiPath Promote` workflow to promote this exact artifact.
"@ | Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY
}
