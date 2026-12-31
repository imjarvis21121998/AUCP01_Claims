[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$required = @('UIPATH_ORGANIZATION', 'UIPATH_CLIENT_ID', 'UIPATH_CLIENT_SECRET')
foreach ($name in $required) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) { throw "Missing environment variable: $name" }
}

$scope = 'OR.Assets OR.BackgroundTasks OR.Execution OR.Folders OR.Robots.Read OR.Machines.Read OR.Jobs OR.TestSets OR.TestSetExecutions OR.Monitoring OR.Settings.Read'
$tokenUrl = "https://cloud.uipath.com/$($env:UIPATH_ORGANIZATION)/identity_/connect/token"
$body = @{
    grant_type = 'client_credentials'
    client_id = $env:UIPATH_CLIENT_ID
    client_secret = $env:UIPATH_CLIENT_SECRET
    scope = $scope
}
try {
    $response = Invoke-RestMethod -Method Post -Uri $tokenUrl -ContentType 'application/x-www-form-urlencoded' -Body $body
}
catch {
    throw "UiPath OAuth token request failed. Check organization slug, External Application type/scopes, Client ID and Client Secret. Details: $($_.Exception.Message)"
}
if ([string]::IsNullOrWhiteSpace([string]$response.access_token)) { throw 'Identity Server did not return an access token.' }
Write-Host 'OAuth client-credentials authentication succeeded. Access token intentionally withheld.'
