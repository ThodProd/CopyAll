param(
    [Parameter(Mandatory)][string]$HubRoot,
    [string]$OutputDirectory,
    [string]$SdkTools,
    [string]$SigningThumbprint = '0E85D468BD75DF47E5B93DBE77C5141A2B6BCFED'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$HubRoot = [IO.Path]::GetFullPath($HubRoot)
if (!$SdkTools) {
    $SdkTools = Join-Path $HubRoot '.tools/sdk/bin/10.0.26100.0/x64'
}
$SdkTools = [IO.Path]::GetFullPath($SdkTools)
if ($OutputDirectory) {
    $OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
}

Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $manifest = Get-Content hub/manifest.json -Raw | ConvertFrom-Json
    if (!$OutputDirectory) {
        $OutputDirectory = Join-Path $PWD "artifacts/hub-release/$($manifest.version)"
    }
    $cargo = cargo metadata --locked --no-deps --format-version 1 | ConvertFrom-Json
    if ($cargo.packages | Where-Object version -NE $manifest.version) {
        throw 'CopyAll version mismatch'
    }

    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    cargo build --workspace --locked --release
    $buildCode = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($buildCode) { throw 'CopyAll build failed' }
    $release = Join-Path $cargo.target_directory 'release'
    $build = Join-Path (Get-Location).Path ('artifacts/hub-' + [guid]::NewGuid().ToString('N'))
    $stage = Join-Path $build 'package'
    New-Item -ItemType Directory -Path "$stage/worker", "$stage/ui" -Force | Out-Null

    Copy-Item "$release/copyall-worker.exe" "$stage/worker/CopyAll.Worker.exe"
    Copy-Item hub/ui/index.html, hub/ui/app.js, hub/ui/style.css "$stage/ui/"
    Copy-Item (Join-Path $HubRoot 'sdk/thodhub.js') "$stage/ui/thodhub.js"
    Copy-Item hub/manifest.json "$stage/manifest.json"
    & (Join-Path $HubRoot 'scripts/package-module.ps1') -PackageDirectory $stage `
        -Repository 'ThodProd/CopyAll' -OutputDirectory $OutputDirectory `
        -Notes 'CopyAll переписан на Rust. Команда «Копировать полный путь» теперь живёт в общем меню «ThodHUB» вместе с другими программами хаба, поэтому повторный пункт из меню Windows 11 убран. В ThodHUB остались настройки меню и автозапуска.'
} finally {
    Pop-Location
}
