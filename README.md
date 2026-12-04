# meraki-dashboard-tools

PowerShell reports for **Cisco Meraki** using the Dashboard API v1, covering Systems Manager (MDM) device inventory and network device health across an organisation.

| Script | What it reports |
|---|---|
| [`Get-MerakiSMInventory.ps1`](Get-MerakiSMInventory.ps1) | Every device enrolled in Meraki Systems Manager, across all SM networks, flagging devices that haven't checked in for N days |
| [`Get-MerakiOfflineDevices.ps1`](Get-MerakiOfflineDevices.ps1) | Network devices (APs, switches, appliances, cameras) that are offline, alerting or dormant, with the network name and when they last reported |
| [`MerakiApi.psm1`](MerakiApi.psm1) | `Invoke-MerakiApi`: authentication, `Link`-header paging and automatic retry on HTTP 429 rate limits |

## Setup

1. Dashboard → **Organization → API & Webhooks** → generate an API key. Use a **read-only** admin account, since both reports only read.
2. Keep the key in an environment variable, never in the scripts:

```powershell
$env:MERAKI_API_KEY = '<key>'      # better: load it from SecretManagement / a vault

./Get-MerakiSMInventory.ps1 -StaleDays 30 -CsvPath ./sm-inventory.csv
./Get-MerakiOfflineDevices.ps1
```

Both scripts check every organisation the key can see. Use `-OrganizationId` to limit them to one.

## Rate limits

The Dashboard API allows about 10 requests per second per organisation. `Invoke-MerakiApi` waits for the `Retry-After` time when it gets a 429 and then retries, so large organisations complete without errors.

## Licence

MIT
