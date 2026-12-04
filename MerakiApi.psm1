# Minimal Meraki Dashboard API v1 client: auth, Link-header paging, 429 retry.
# API key comes from the MERAKI_API_KEY environment variable.

$script:BaseUri = 'https://api.meraki.com/api/v1'

function Invoke-MerakiApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,          # e.g. /organizations
        [string]$Query = '',                          # e.g. perPage=1000
        [switch]$NoPaging,
        [int]$MaxRetries = 5
    )

    if (-not $env:MERAKI_API_KEY) { throw 'Set the MERAKI_API_KEY environment variable first.' }
    $headers = @{ Authorization = "Bearer $env:MERAKI_API_KEY"; Accept = 'application/json' }
    $uri = "$script:BaseUri$Path" + $(if ($Query) { "?$Query" } else { '' })

    while ($uri) {
        $attempt = 0
        while ($true) {
            try {
                $resp = Invoke-WebRequest -Uri $uri -Headers $headers -Method GET -UseBasicParsing
                break
            } catch {
                $status = $_.Exception.Response.StatusCode.value__
                if ($status -eq 429 -and $attempt -lt $MaxRetries) {
                    $attempt++
                    $wait = 2
                    $retryAfter = $_.Exception.Response.Headers['Retry-After']
                    if ($retryAfter) { $wait = [int]([string]$retryAfter) }
                    Write-Verbose "Rate limited; waiting $wait s (attempt $attempt)"
                    Start-Sleep -Seconds $wait
                } else { throw }
            }
        }

        $data = $resp.Content | ConvertFrom-Json
        $data   # emit (arrays unroll into the pipeline)

        $uri = $null
        if (-not $NoPaging) {
            $link = [string]($resp.Headers['Link'] -join ',')
            $m = [regex]::Match($link, '<([^>]+)>;\s*rel=next')
            if ($m.Success) { $uri = $m.Groups[1].Value }
        }
    }
}

function Get-MerakiOrganization {
    [CmdletBinding()]
    param([string]$OrganizationId)
    $orgs = Invoke-MerakiApi -Path '/organizations'
    if ($OrganizationId) { $orgs | Where-Object id -eq $OrganizationId } else { $orgs }
}

Export-ModuleMember -Function Invoke-MerakiApi, Get-MerakiOrganization
