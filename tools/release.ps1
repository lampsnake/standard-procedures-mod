param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$Notes = '',
    [switch]$SkipGit,
    [switch]$SkipPublish,
    [string]$BasePck = 'D:\Standard Procedures\Standard_Procedures.pck.orig'
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$release = Join-Path $root 'release'
$overlay = Join-Path $root 'build\overlay'
$launcherExe = Join-Path $root 'launcher\bin\SPModLauncher.exe'
$pck = Join-Path $release 'Standard_Procedures.pck'
$overlayZip = Join-Path $release 'overlay.zip'
$manifestPath = Join-Path $release 'manifest.json'
$assetExe = Join-Path $release 'SPModLauncher.exe'

if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must be X.Y.Z, got: $Version" }
if (-not (Test-Path -LiteralPath $BasePck -PathType Leaf)) { throw "Base PCK not found: $BasePck" }
if (-not $SkipPublish -and -not $SkipGit -and [string]::IsNullOrWhiteSpace($Notes)) { throw 'Notes are required for a GitHub release' }
if (-not $SkipGit -and (& git -C $root rev-parse -q --verify "refs/tags/v$Version" 2>$null)) {
    throw "Tag v$Version already exists"
}

New-Item -ItemType Directory -Force $release | Out-Null

Write-Host 'Building overlay...'
& (Join-Path $root 'tools\build_mod.ps1') | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'build_mod.ps1 failed' }

Write-Host 'Building launcher...'
& (Join-Path $root 'launcher\build.ps1')
if ($LASTEXITCODE -ne 0) { throw 'launcher\build.ps1 failed' }

Write-Host 'Packing full PCK...'
$pckTmp = $pck + '.new'
$packErr = $pckTmp + '.err'
if (Test-Path -LiteralPath $pckTmp) { Remove-Item -LiteralPath $pckTmp -Force }
# The launcher is a GUI-subsystem exe: PowerShell does not wait for it, so wait explicitly.
$packArgs = '--pack "{0}" "{1}" "{2}"' -f $BasePck, $overlay, $pckTmp
$pack = Start-Process -FilePath $launcherExe -ArgumentList $packArgs -Wait -PassThru -NoNewWindow -RedirectStandardError $packErr
if ($pack.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $pckTmp -PathType Leaf)) {
    $msg = if (Test-Path -LiteralPath $packErr) { Get-Content -LiteralPath $packErr -Raw } else { '' }
    Remove-Item -LiteralPath $packErr -Force -ErrorAction SilentlyContinue
    throw "PCK packing failed (exit $($pack.ExitCode)): $msg"
}
Remove-Item -LiteralPath $packErr -Force -ErrorAction SilentlyContinue
Move-Item -LiteralPath $pckTmp -Destination $pck -Force

Write-Host 'Archiving overlay...'
$zipTmp = Join-Path $release 'overlay.new.zip'
if (Test-Path -LiteralPath $zipTmp) { Remove-Item -LiteralPath $zipTmp -Force }
# Compress-Archive can add directory entries; the manifest lists files only.
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($overlay, $zipTmp, [IO.Compression.CompressionLevel]::Optimal, $false)
Move-Item -LiteralPath $zipTmp -Destination $overlayZip -Force

Copy-Item -LiteralPath $launcherExe -Destination $assetExe -Force

function Update-GistLatest([string]$Version) {
    $gistId = '049ad53f3f33579951fb2f79712db0e0'
    $g = & gh api "/gists/$gistId" | ConvertFrom-Json
    $meta = $g.files.'meta.json'.content | ConvertFrom-Json
    $meta | Add-Member -NotePropertyName latest_version -NotePropertyValue $Version -Force
    $content = $meta | ConvertTo-Json -Compress
    $payload = @{ files = @{ 'meta.json' = @{ content = $content } } } | ConvertTo-Json -Depth 6 -Compress
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("spmod_gist_" + [guid]::NewGuid().ToString('N') + '.json')
    [IO.File]::WriteAllText($tmp, $payload, (New-Object Text.UTF8Encoding($false)))
    try {
        & gh api --method PATCH "/gists/$gistId" --input $tmp | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'gh api PATCH gist failed' }
    } finally {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}

function Get-Sha256([string]$Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

$overlayDir = (Get-Item -LiteralPath $overlay).FullName
$overlayFiles = @(Get-ChildItem -LiteralPath $overlay -Recurse -File |
    ForEach-Object { $_.FullName.Substring($overlayDir.Length + 1).Replace('\', '/') } |
    Sort-Object)
if ($overlayFiles.Count -eq 0) { throw "No files in $overlay" }

$baseSha = Get-Sha256 $BasePck
$pckSha = Get-Sha256 $pck
$overlaySha = Get-Sha256 $overlayZip
$baseSize = (Get-Item -LiteralPath $BasePck).Length
$pckSize = (Get-Item -LiteralPath $pck).Length
$overlaySize = (Get-Item -LiteralPath $overlayZip).Length

$data = [ordered]@{
    version = $Version
    notes   = $Notes
    base    = [ordered]@{ sha256 = $baseSha; size = $baseSize }
    pck     = [ordered]@{ sha256 = $pckSha; size = $pckSize }
    overlay = [ordered]@{ url = 'overlay.zip'; sha256 = $overlaySha; size = $overlaySize; files = $overlayFiles }
    full    = [ordered]@{ url = 'Standard_Procedures.pck'; sha256 = $pckSha; size = $pckSize }
}
$json = ($data | ConvertTo-Json -Depth 5) + "`n"
[IO.File]::WriteAllText($manifestPath, $json, (New-Object Text.UTF8Encoding($false)))

Write-Host "release ready: $release (pck sha256 $pckSha, $($overlayFiles.Count) overlay files)"

if (-not $SkipGit) {
    & git -C $root add -- src launcher tools tests docs README.md
    if ($LASTEXITCODE -ne 0) { throw 'git add failed' }
    if (& git -C $root diff --cached --name-only) {
        & git -C $root commit -m "release v$Version"
        if ($LASTEXITCODE -ne 0) { throw 'git commit failed' }
    }
    & git -C $root tag "v$Version"
    if ($LASTEXITCODE -ne 0) { throw "git tag v$Version failed" }
    & git -C $root push origin HEAD
    if ($LASTEXITCODE -ne 0) { throw 'git push failed' }
    & git -C $root push origin "v$Version"
    if ($LASTEXITCODE -ne 0) { throw 'git push tag failed' }
}

if (-not $SkipPublish -and -not $SkipGit) {
    $notesPath = Join-Path $release 'notes.txt'
    [IO.File]::WriteAllText($notesPath, $Notes, (New-Object Text.UTF8Encoding($false)))
    & gh release create "v$Version" $manifestPath $overlayZip $pck $assetExe `
        --repo lampsnake/standard-procedures-mod --title "v$Version" --notes-file $notesPath --latest
    if ($LASTEXITCODE -ne 0) { throw 'gh release create failed' }
    Update-GistLatest $Version
}

Write-Host 'done'
