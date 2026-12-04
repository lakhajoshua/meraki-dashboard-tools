<#
.SYNOPSIS
    Inventory of Meraki Systems Manager (MDM) devices, flagging ones that stopped checking in.

.EXAMPLE
    ./Get-MerakiSMInventory.ps1 -StaleDays 30 -CsvPath ./sm-inventory.csv
#>
[CmdletBinding()]
param(
    [string]$OrganizationId,
    [int]$StaleDays = 30,
    [string]$CsvPath
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MerakiApi.psm1') -Force

$cutoff = [DateTimeOffset]::UtcNow.AddDays(-$StaleDays).ToUnixTimeSeconds()
$report = [System.Collections.Generic.List[object]]::new()

foreach ($org in Get-MerakiOrganization -OrganizationId $OrganizationId) {
    $smNetworks = Invoke-MerakiApi -Path "/organizations/$($org.id)/networks" -Query 'perPage=1000' |
        Where-Object { @($_.productTypes) -contains 'systemsManager' }

    foreach ($net in $smNetworks) {
        Write-Verbose "Reading $($org.name) / $($net.name)"
        $query = 'perPage=1000&fields[]=lastConnected&fields[]=ownerEmail&fields[]=osName'
        foreach ($d in Invoke-MerakiApi -Path "/networks/$($net.id)/sm/devices" -Query $query) {
            $last = if ($d.lastConnected) { [DateTimeOffset]::FromUnixTimeSeconds([int64]$d.lastConnected).LocalDateTime } else { $null }
            $report.Add([pscustomobject]@{
                Organization  = $org.name
                Network       = $net.name
                Name          = $d.name
                Owner         = $d.ownerEmail
                OS            = $d.osName
                Model         = $d.systemModel
                Serial        = $d.serialNumber
                Tags          = (@($d.tags) -join ', ')
                LastConnected = $last
                Stale         = (-not $d.lastConnected) -or ([int64]$d.lastConnected -lt $cutoff)
            })
        }
    }
}

$stale = @($report | Where-Object Stale)
Write-Host ("{0} Systems Manager devices, {1} not seen in {2}+ days." -f $report.Count, $stale.Count, $StaleDays)
$report | Group-Object OS | Sort-Object Count -Descending | Select-Object Count, @{ n = 'OS'; e = { $_.Name } } | Format-Table -AutoSize | Out-Host
if ($stale) { $stale | Sort-Object LastConnected | Format-Table Name, Owner, OS, LastConnected -AutoSize | Out-Host }

if ($CsvPath) { $report | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding utf8; Write-Host "Saved to $CsvPath" }
$report
