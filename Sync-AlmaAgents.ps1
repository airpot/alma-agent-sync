param([ValidateSet('Preview', 'Apply')][string]$Mode = 'Preview')

$ErrorActionPreference = 'Stop'

function Read-AlmaAgents {
    $response = Invoke-RestMethod -Uri 'http://localhost:23001/api/settings' -TimeoutSec 15
    $settings = $response.agents
    if ($null -eq $settings -or -not $settings.PSObject.Properties['profiles']) {
        throw 'Unexpected Alma settings format.'
    }
    $settings
}

function Convert-ProfileToJson($Profile) {
    ConvertTo-Json -InputObject $Profile -Depth 50 -Compress
}

$sourceText = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot 'alma-agent-profiles.json')
$source = @(ConvertFrom-Json -InputObject $sourceText | ForEach-Object { $_ })
if ($source.Count -eq 0) { throw 'The source profile list is empty.' }
$sourceById = @{}
foreach ($profile in $source) {
    if ($profile.id -notmatch '^[a-z][a-z0-9-]*$' -or $sourceById.ContainsKey($profile.id) -or
        $profile.prompt -isnot [string] -or [string]::IsNullOrWhiteSpace($profile.prompt)) {
        throw 'The source includes an invalid or duplicate profile.'
    }
    $sourceById[$profile.id] = $profile
}

$target = Read-AlmaAgents
$targetById = @{}
foreach ($profile in $target.profiles) {
    if (-not $profile.id -or $targetById.ContainsKey($profile.id)) {
        throw 'The destination includes an invalid or duplicate profile.'
    }
    $targetById[$profile.id] = $profile
}

$changed = @($source | Where-Object {
    -not $targetById.ContainsKey($_.id) -or
        (Convert-ProfileToJson $_) -cne (Convert-ProfileToJson $targetById[$_.id])
})
$destinationOnly = @($target.profiles | Where-Object { -not $sourceById.ContainsKey($_.id) })
Write-Output ('Changes: {0}. Destination-only profiles kept: {1}.' -f $changed.Count, $destinationOnly.Count)
foreach ($profile in $changed) { Write-Output $profile.id }
if ($Mode -eq 'Preview' -or $changed.Count -eq 0) { return }

$backupPath = Join-Path $PSScriptRoot ('agents-before-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
ConvertTo-Json -InputObject @($target.profiles) -Depth 50 | Set-Content -LiteralPath $backupPath -Encoding UTF8
$target.profiles = @($source) + $destinationOnly
$body = ConvertTo-Json -InputObject @{ data = @{ settings = @{ agents = $target } } } -Depth 50 -Compress
$result = Invoke-RestMethod -Uri 'http://localhost:23001/api/data/import' -Method Post `
    -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 15
if (-not $result.results.settings.imported) { throw "Alma did not confirm the import. Backup: $backupPath" }

$actual = Read-AlmaAgents
$actualById = @{}
foreach ($profile in $actual.profiles) { $actualById[$profile.id] = $profile }
foreach ($profile in $target.profiles) {
    if ((Convert-ProfileToJson $profile) -cne (Convert-ProfileToJson $actualById[$profile.id])) {
        throw "Read-back differs for $($profile.id). Backup: $backupPath"
    }
}
if ($actual.profiles.Count -ne $target.profiles.Count) { throw "Profile count differs. Backup: $backupPath" }
Write-Output ('Verified {0} profiles. Backup: {1}' -f $actual.profiles.Count, $backupPath)
