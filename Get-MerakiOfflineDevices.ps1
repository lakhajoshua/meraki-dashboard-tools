<#
.SYNOPSIS
    Lists Meraki network devices that are offline, alerting or dormant.

.EXAMPLE
    ./Get-MerakiOfflineDevices.ps1 -CsvPath ./offline.csv
#>
[CmdletBinding()]
param(
    [string]$OrganizationId,
    [string]$CsvPath
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MerakiApi.psm1') -Force

$report = [System.Collections.Generic.List[object]]::new()
foreach ($org in Get-MerakiOrganization -OrganizationId $OrganizationId) {
    $networks = @{}
    Invoke-MerakiApi -Path "/organizations/$($org.id)/networks" -Query 'perPage=1000' | ForEach-Object { $networks[$_.id] = $_.name }

    $statuses = Invoke-MerakiApi -Path "/organizations/$($org.id)/devices/statuses" -Query 'perPage=1000'
    foreach ($s in $statuses) {
        $report.Add([pscustomobject]@{
            Organization = $org.name
            Network      = $networks[$s.networkId]
            Name         = if ($s.name) { $s.name } else { $s.mac }
            Model        = $s.model
            Product      = $s.productType
            Serial       = $s.serial
            Status       = $s.status
            LastReported = if ($s.lastReportedAt) { ([datetime]$s.lastReportedAt).ToLocalTime() } else { $null }
            PublicIp     = $s.publicIp
        })
    }
}

$problem = @($report | Where-Object Status -in 'offline', 'alerting', 'dormant')
Write-Host ("{0} devices: {1}" -f $report.Count, (($report | Group-Object Status | ForEach-Object { "$($_.Count) $($_.Name)" }) -join ', '))
if ($problem) {
    $problem | Sort-Object Status, Network, Name | Format-Table Status, Network, Name, Model, LastReported -AutoSize | Out-Host
} else {
    Write-Host 'Everything is online.'
}

if ($CsvPath) { $report | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding utf8; Write-Host "Saved to $CsvPath" }
$problem
