[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($env:PR_LABELS_JSON)) {
    throw 'PR_LABELS_JSON is empty. Add exactly one deployment label to the pull request.'
}
try { $labels = @($env:PR_LABELS_JSON | ConvertFrom-Json) }
catch { throw "Could not parse pull request labels: $($_.Exception.Message)" }

$allowed = @('deploy:dev', 'deploy:test', 'deploy:prod')
$targets = @($labels | Where-Object { $_ -in $allowed })
if ($targets.Count -ne 1) {
    throw "Expected exactly one deployment label ($($allowed -join ', ')); found $($targets.Count). Deployment is blocked."
}

$target = $targets[0]
switch ($target) {
    'deploy:dev'  { $folder = $env:UIPATH_DEV_FOLDER;  $name = 'DEV' }
    'deploy:test' { $folder = $env:UIPATH_TEST_FOLDER; $name = 'TEST' }
    'deploy:prod' { $folder = $env:UIPATH_PROD_FOLDER; $name = 'PROD' }
    default { throw "Unsupported deployment label: $target" }
}
if ([string]::IsNullOrWhiteSpace($folder)) {
    throw "The repository variable for the $name Orchestrator folder is empty."
}

"UIPATH_TARGET=$name" | Add-Content -Path $env:GITHUB_ENV
"UIPATH_FOLDER_NAME=$folder" | Add-Content -Path $env:GITHUB_ENV
Write-Host "Resolved pull request deployment label '$target' to Orchestrator folder '$folder'."
if ($env:GITHUB_STEP_SUMMARY) {
    @(
        '## Deployment routing'
        "- PR label: $target"
        "- Target: $name"
        "- Orchestrator folder: $folder"
    ) | Add-Content -Path $env:GITHUB_STEP_SUMMARY
}
