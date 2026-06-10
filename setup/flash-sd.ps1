# flash-sd.ps1
# Writes cloud-init config to an SD card's system-boot partition.
# Sets static WiFi (wlan0) and hostname. Run as Administrator on Windows.
#
# Usage: Edit the variables below, insert SD card, run script.

param(
    [string]$Hostname   = "redacted-hostname",
    [string]$StaticIP   = "redacted",
    [string]$Gateway    = "redacted",
    [string]$WifiSSID   = "YOUR_WIFI_SSID",
    [string]$WifiPass   = "YOUR_WIFI_PASSWORD",
    [string]$InstanceID = "homelab-v1"
)

$vol = Get-Volume | Where-Object { $_.FileSystemLabel -eq "system-boot" -and $_.FileSystem -eq "FAT32" }
if (-not $vol) {
    Write-Host "ERROR: system-boot partition not found. Insert SD card first." -ForegroundColor Red
    exit 1
}

if (-not $vol.DriveLetter) {
    $part = Get-Partition | Where-Object {
        try { (Get-Volume -Partition $_ -ErrorAction Stop).FileSystemLabel -eq "system-boot" } catch { $false }
    }
    if ($part) {
        try { $part | Set-Partition -NewDriveLetter E -ErrorAction Stop } catch {}
    }
}

$vol = Get-Volume -DriveLetter E -ErrorAction SilentlyContinue
if (-not $vol) {
    Write-Host "ERROR: Could not mount as E:. Run as Administrator." -ForegroundColor Red
    exit 1
}

$dl = "E:\"
$utf8NoBom = New-Object System.Text.UTF8Encoding $False

Write-Host "Writing meta-data (instance-id: $InstanceID)..." -ForegroundColor Cyan
$metaContent = "instance-id: $InstanceID`nlocal-hostname: $Hostname`n"
[System.IO.File]::WriteAllText("${dl}meta-data", $metaContent, $utf8NoBom)

Write-Host "Writing user-data (WiFi + static IP on wlan0)..." -ForegroundColor Cyan
$userDataRaw = @"
#cloud-config
write_files:
  - path: /etc/netplan/99-static.yaml
    permissions: '0600'
    content: |
      network:
        version: 2
        ethernets:
          eth0:
            optional: true
            dhcp4: false
        wifis:
          wlan0:
            optional: true
            dhcp4: false
            addresses:
              - $StaticIP/24
            routes:
              - to: default
                via: $Gateway
            nameservers:
              addresses:
                - $Gateway
            access-points:
              "$WifiSSID":
                password: "$WifiPass"

runcmd:
  - chmod 600 /etc/netplan/99-static.yaml
  - netplan apply
"@

$userData = $userDataRaw -replace "`r`n", "`n"
[System.IO.File]::WriteAllText("${dl}user-data", $userData, $utf8NoBom)

$bytes = [System.IO.File]::ReadAllBytes("${dl}user-data")
if ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    Write-Host "ERROR: BOM detected in user-data." -ForegroundColor Red
    exit 1
}
Write-Host "Verified: no BOM. user-data starts: 0x$($bytes[0].ToString('X2')) 0x$($bytes[1].ToString('X2')) (want 23 63)" -ForegroundColor Green

Write-Host ""
Write-Host "Done. Safely eject E: then insert into Pi and power on." -ForegroundColor Green
Write-Host "Pi will connect to $WifiSSID at $StaticIP within ~2 minutes."
