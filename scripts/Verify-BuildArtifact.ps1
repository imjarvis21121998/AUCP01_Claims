[CmdletBinding()]
param(
    [string]$ArtifactPath = 'artifacts',
    [string]$ExpectedRunId
)
$ErrorActionPreference = 'Stop'
$artifactRoot = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $ArtifactPath))
$manifestPath = Join-Path $artifactRoot 'artifact-manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'artifact-manifest.json is missing.' }
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$packagePath = Join-Path $artifactRoot ([string]$manifest.packageFile)
if (-not (Test-Path -LiteralPath $packagePath -PathType Leaf)) { throw "Package file '$($manifest.packageFile)' is missing." }
if ($ExpectedRunId -and [string]$manifest.runId -ne [string]$ExpectedRunId) {
    throw "Artifact run ID mismatch. Expected $ExpectedRunId; manifest contains $($manifest.runId)."
}
$actualHash = (Get-FileHash -LiteralPath $packagePath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualHash -ne ([string]$manifest.sha256).ToLowerInvariant()) {
    throw 'SHA-256 verification failed. The package artifact may be corrupt or altered.'
}
Write-Host 'Artifact integrity verification passed.'
Write-Host "Package: $($manifest.packageFile)"
Write-Host "Version: $($manifest.packageVersion)"
Write-Host "Source commit: $($manifest.commit)"
Write-Host "Source run ID: $($manifest.runId)"
Write-Host "SHA-256: $actualHash"
