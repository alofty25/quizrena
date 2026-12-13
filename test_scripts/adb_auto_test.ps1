$ErrorActionPreference = "Stop"

$LogDir = Join-Path $PSScriptRoot "logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$LogFile = Join-Path $LogDir "auto_test_$Timestamp.log"

function Run-Step {
    param([string]$Label, [scriptblock]$Command)
    Write-Host "==> $Label"
    "==> $Label" | Out-File -FilePath $LogFile -Append -Encoding utf8
    & $Command 2>&1 | Tee-Object -FilePath $LogFile -Append
    if ($LASTEXITCODE -ne 0) {
        throw "Step failed ($LASTEXITCODE): $Label"
    }
}

Run-Step "Format check" { dart format --output=none --set-exit-if-changed lib test integration_test }
Run-Step "Static analysis" { flutter analyze --fatal-infos --fatal-warnings }
Run-Step "Unit and widget tests" { flutter test --reporter expanded }

$IntegrationTests = Get-ChildItem -Path "integration_test" -Filter "*_test.dart" -Recurse -ErrorAction SilentlyContinue
if ($IntegrationTests) {
    $AdbDevices = & adb devices 2>$null
    $OnlineDevice = $AdbDevices | Select-String -Pattern "\tdevice$" | Select-Object -First 1
    if ($OnlineDevice) {
        $DeviceId = ($OnlineDevice.ToString() -split "\s+")[0]
        Run-Step "ADB integration tests ($DeviceId)" { flutter test integration_test -d $DeviceId --reporter expanded }
    } else {
        Write-Host "No online ADB emulator/device detected; skipped integration_test."
    }
}

Write-Host "All checks passed. Log: $LogFile"
