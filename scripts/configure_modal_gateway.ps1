[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^https://tumazir--ai-qari-pronunciation-review-web(?:\.[a-z0-9-]+)?\.modal\.run/?$')]
    [string]$Endpoint
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$config = Get-Content -LiteralPath (Join-Path $repoRoot 'supabase/config.toml') -Raw
if ($config -notmatch '(?m)^project_id\s*=\s*"([^"]+)"') {
    throw 'Cannot determine the authorized Supabase project.'
}
$projectRef = $Matches[1]
$credentialPath = Join-Path $env:USERPROFILE '.config/ai-qari/modal-proxy.json'
$proxy = Get-Content -LiteralPath $credentialPath -Raw | ConvertFrom-Json
if (-not $proxy.'Modal-Key' -or -not $proxy.'Modal-Secret') {
    throw 'The private Modal proxy credentials are unavailable.'
}
$tempEnv = Join-Path ([IO.Path]::GetTempPath()) ('ai-qari-modal-{0}.env' -f [guid]::NewGuid().ToString('N'))
try {
    [IO.File]::WriteAllLines($tempEnv, @(
        "MODAL_PRONUNCIATION_URL=$($Endpoint.TrimEnd('/'))"
        "MODAL_PROXY_KEY=$($proxy.'Modal-Key')"
        "MODAL_PROXY_SECRET=$($proxy.'Modal-Secret')"
    ), [Text.UTF8Encoding]::new($false))
    & npx --yes supabase secrets set --env-file $tempEnv --project-ref $projectRef
    if ($LASTEXITCODE -ne 0) { throw 'Could not configure the private model gateway secrets.' }
} finally {
    if (Test-Path -LiteralPath $tempEnv) { Remove-Item -LiteralPath $tempEnv -Force }
    $proxy = $null
}
