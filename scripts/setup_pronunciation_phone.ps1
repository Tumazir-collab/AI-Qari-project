param(
    [string]$Serial,
    [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
    [switch]$CompareZipformer
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
Push-Location -LiteralPath $projectRoot
try {
    foreach ($command in 'uv', 'adb') {
        if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
            throw "Required command '$command' is unavailable. Install uv and Android Platform Tools, then reopen PowerShell."
        }
    }

    if (-not $Serial) {
        $phones = @(adb devices | Select-String '^([^\s]+)\s+device$' | ForEach-Object {
            $_.Matches[0].Groups[1].Value
        } | Where-Object { $_ -notlike 'emulator-*' })
        if ($phones.Count -eq 0) {
            throw 'No authorized physical Android phone was found. Unlock it, enable USB debugging, and accept the authorization prompt.'
        }
        if ($phones.Count -gt 1) {
            throw "Multiple phones are connected: $($phones -join ', '). Run again with -Serial <device-id>."
        }
        $Serial = $phones[0]
    }

    $resolvedApk = [System.IO.Path]::GetFullPath((Join-Path $projectRoot $ApkPath))
    if (-not (Test-Path -LiteralPath $resolvedApk -PathType Leaf)) {
        throw "APK not found at '$resolvedApk'. Copy the configured APK there, or pass -ApkPath <path>."
    }

    function Get-PronunciationHealth {
        try {
            Invoke-RestMethod 'http://127.0.0.1:8765/health' -TimeoutSec 3
        } catch {
            $null
        }
    }

    $health = Get-PronunciationHealth
    if ($health -and ($health.service_version -ne 'local-model-comparison-v6' -or $health.lesson_item_count -ne 716)) {
        throw 'An older pronunciation service owns port 8765. Stop its PowerShell window, then run this setup again.'
    }
    if (-not $health) {
        $serviceScript = Join-Path $PSScriptRoot 'start_pronunciation_service.ps1'
        $quotedScript = '"' + $serviceScript + '"'
        $launchArgs = @(
            '-NoExit', '-ExecutionPolicy', 'Bypass', '-File', $quotedScript, '-Install'
        )
        if ($CompareZipformer) { $launchArgs += '-CompareZipformer' }
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $launchArgs
        Write-Host 'Installing/loading the pronunciation model in a second window. The first run downloads several GB.'
        $deadline = [DateTime]::UtcNow.AddMinutes(30)
        do {
            Start-Sleep -Seconds 2
            $health = Get-PronunciationHealth
        } until (($health.service_version -eq 'local-model-comparison-v6' -and $health.lesson_item_count -eq 716) -or [DateTime]::UtcNow -ge $deadline)
        if (-not $health.ready -or $health.service_version -ne 'local-model-comparison-v6' -or $health.lesson_item_count -ne 716) {
            throw 'The pronunciation service did not become ready within 30 minutes. Read the model-service window for the exact error.'
        }
    }
    if ($CompareZipformer -and -not $health.zipformer.ready) {
        throw 'Zipformer is unavailable. Start the service with -CompareZipformer and check /health before installing the comparison APK.'
    }

    adb -s $Serial install -r $resolvedApk
    if ($LASTEXITCODE -ne 0) { throw 'APK installation failed.' }
    adb -s $Serial reverse tcp:8765 tcp:8765
    if ($LASTEXITCODE -ne 0) { throw 'USB port forwarding failed.' }
    adb -s $Serial shell am force-stop com.example.ai_qari_project
    adb -s $Serial shell am start -n com.example.ai_qari_project/.MainActivity
    if ($LASTEXITCODE -ne 0) { throw 'The app could not be launched.' }

    Write-Host "Ready: phone $Serial is connected to $($health.model) on $($health.device)."
    Write-Host 'Keep the model-service window and USB cable connected while testing.'
} finally {
    Pop-Location
}
