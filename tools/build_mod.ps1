param(
    [string]$OutDir = (Join-Path $PSScriptRoot '..\build\overlay'),
    [string]$GdrePath = ''
)
$ErrorActionPreference = 'Stop'

if (-not $GdrePath) { $GdrePath = $env:GDRE_TOOLS }
if (-not $GdrePath) { $GdrePath = Join-Path $PSScriptRoot '..\.tools\gdre\gdre_tools.exe' }
if (-not (Test-Path -LiteralPath $GdrePath -PathType Leaf)) { Write-Error "gdre_tools.exe not found: $GdrePath"; exit 1 }
$GdrePath = (Get-Item -LiteralPath $GdrePath).FullName

$srcDir = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\src')).Path
$OutDir = [IO.Path]::GetFullPath($OutDir)
$files = @(Get-ChildItem -LiteralPath $srcDir -Recurse -File -Filter *.gd)
if ($files.Count -eq 0) { Write-Error "No .gd files in $srcDir"; exit 1 }

$stage = Join-Path ([IO.Path]::GetTempPath()) ("spmod_build_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    if (Test-Path -LiteralPath $OutDir) { Remove-Item -LiteralPath $OutDir -Recurse -Force }
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    $built = @()
    foreach ($file in $files) {
        $rel = $file.FullName.Substring($srcDir.Length).TrimStart('\', '/')
        $relDir = Split-Path -Parent $rel
        $tmpOut = if ($relDir) { Join-Path $stage $relDir } else { $stage }
        New-Item -ItemType Directory -Path $tmpOut -Force | Out-Null
        & $GdrePath --headless "--compile=$($file.FullName)" --bytecode=4.5.0-stable "--output=$tmpOut" | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-Error "gdre failed ($LASTEXITCODE) on $rel"; exit 1 }
        $gdc = Join-Path $tmpOut ($file.BaseName + '.gdc')
        if (-not (Test-Path -LiteralPath $gdc -PathType Leaf)) { Write-Error "No .gdc produced for $rel"; exit 1 }
        $bytes = [IO.File]::ReadAllBytes($gdc)
        if ($bytes.Length -lt 8 -or [BitConverter]::ToString($bytes, 0, 8) -ne '47-44-53-43-65-00-00-00') { Write-Error "Bad GDSC header for $rel"; exit 1 }
        $dest = Join-Path $OutDir ($rel + 'c')
        New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
        Copy-Item -LiteralPath $gdc -Destination $dest -Force
        $built += ($rel + 'c').Replace('\', '/')
    }
    $built | Sort-Object | ForEach-Object { Write-Output $_ }
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
