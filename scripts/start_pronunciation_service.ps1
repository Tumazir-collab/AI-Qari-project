param([switch]$Install, [switch]$CompareZipformer)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
Push-Location -LiteralPath $projectRoot
try {
    $noiseEnvPath = Join-Path $projectRoot 'services\pronunciation\.env'
    if (-not $env:OPENROUTER_API_KEY -and (Test-Path -LiteralPath $noiseEnvPath)) {
        $noiseKeyLine = Get-Content -LiteralPath $noiseEnvPath | Where-Object { $_ -match '^OPENROUTER_API_KEY=' } | Select-Object -Last 1
        if ($noiseKeyLine) { $env:OPENROUTER_API_KEY = $noiseKeyLine.Substring('OPENROUTER_API_KEY='.Length).Trim() }
    }
    $pythonPath = Join-Path $projectRoot 'build\pronunciation-venv\Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $pythonPath)) {
        uv venv build/pronunciation-venv --python 3.12
        if ($LASTEXITCODE -ne 0) { throw 'Could not create the isolated Python environment.' }
        $Install = $true
    }
    if ($CompareZipformer) {
        uv pip install --python $pythonPath -r services/pronunciation/requirements-zipformer.txt
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the optional Zipformer runtime.' }
    }
    if ($Install) {
        $torchIndex = if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
            'https://download.pytorch.org/whl/cu128'
        } else {
            Write-Warning 'No NVIDIA GPU detected. The model will use the CPU and may be much slower.'
            'https://download.pytorch.org/whl/cpu'
        }
        uv pip install --python $pythonPath torch==2.8.0 --index-url $torchIndex
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the model runtime.' }
        uv pip install --python $pythonPath -r services/pronunciation/requirements-windows.lock.txt
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the model dependencies.' }
    }
    $env:PYTHONUTF8 = '1'
    $env:HF_HOME = Join-Path $projectRoot 'build\pronunciation-model-cache'
    $env:HF_HUB_DISABLE_SYMLINKS_WARNING = '1'
    $env:HF_HUB_DISABLE_TELEMETRY = '1'
    Write-Host 'Keep this terminal open while testing. Press Ctrl+C to stop.'
    $serviceArgs = @('-u', 'services/pronunciation/server.py')
    if ($CompareZipformer) { $serviceArgs += '--compare-zipformer' }
    & $pythonPath @serviceArgs
} finally {
    Pop-Location
}
