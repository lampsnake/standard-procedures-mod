$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (!(Test-Path $csc)) { throw "csc.exe not found: $csc" }

$outDir = Join-Path $root "bin"
New-Item -ItemType Directory -Force $outDir | Out-Null
$out = Join-Path $outDir "SPModLauncher.exe"
$sources = Get-ChildItem $root -Filter *.cs | ForEach-Object { $_.FullName }

& $csc /nologo /target:winexe /platform:anycpu /optimize+ /out:$out /reference:System.dll /reference:System.Core.dll /reference:System.Web.Extensions.dll /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll /reference:System.Net.Http.dll /reference:System.Windows.Forms.dll /reference:System.Drawing.dll $sources
if ($LASTEXITCODE -ne 0) { throw "csc failed with exit code $LASTEXITCODE" }
Write-Host "built $out"

$signCert = $env:SPMOD_SIGN_CERT
$signThumbprint = $env:SPMOD_SIGN_THUMBPRINT
$signSubject = $env:SPMOD_SIGN_SUBJECT
if ($signCert -or $signThumbprint -or $signSubject) {
    $signtool = $env:SPMOD_SIGNTOOL
    if (-not $signtool) {
        $pf86 = ${env:ProgramFiles(x86)}
        if ($pf86) {
            $kitsRoot = Join-Path $pf86 "Windows Kits\10\bin"
            if (Test-Path $kitsRoot) {
                $signtool = Get-ChildItem -Path $kitsRoot -Directory |
                    Sort-Object { try { [version]$_.Name } catch { [version]"0.0" } } -Descending |
                    ForEach-Object { Join-Path $_.FullName "x64\signtool.exe" } |
                    Where-Object { Test-Path $_ } |
                    Select-Object -First 1
            }
        }
    }
    if (-not $signtool -or -not (Test-Path $signtool)) { throw "signtool.exe not found; set SPMOD_SIGNTOOL" }
    $timestamp = if ($env:SPMOD_SIGN_TIMESTAMP) { $env:SPMOD_SIGN_TIMESTAMP } else { "http://timestamp.digicert.com" }
    $signArgs = @("sign", "/fd", "SHA256", "/tr", $timestamp, "/td", "SHA256")
    $importedThumbprints = @()
    if ($signCert) {
        if ($env:SPMOD_SIGN_PASSWORD) {
            if (-not (Get-Command Import-PfxCertificate -ErrorAction SilentlyContinue)) {
                throw "Import-PfxCertificate not available; cannot sign with SPMOD_SIGN_PASSWORD"
            }
            $securePassword = ConvertTo-SecureString $env:SPMOD_SIGN_PASSWORD -AsPlainText -Force
            $importedCerts = @(Import-PfxCertificate -FilePath $signCert -CertStoreLocation Cert:\CurrentUser\My -Password $securePassword)
            $cert = $importedCerts | Where-Object { $_.HasPrivateKey } | Select-Object -First 1
            if (-not $cert) { $cert = $importedCerts | Select-Object -First 1 }
            if (-not $cert -or -not $cert.Thumbprint) { throw "Import-PfxCertificate failed: $signCert" }
            $importedThumbprints = @($importedCerts | ForEach-Object { $_.Thumbprint } | Where-Object { $_ })
            $signArgs += @("/sha1", $cert.Thumbprint)
        } else {
            $signArgs += @("/f", $signCert)
        }
    } elseif ($signThumbprint) {
        $signArgs += @("/sha1", $signThumbprint)
    } elseif ($signSubject) {
        $signArgs += @("/n", $signSubject)
    }
    $signArgs += $out
    try {
        & $signtool @signArgs
        if ($LASTEXITCODE -ne 0) { throw "signtool failed with exit code $LASTEXITCODE" }
    } finally {
        foreach ($tp in $importedThumbprints) {
            Remove-Item "Cert:\CurrentUser\My\$tp" -ErrorAction SilentlyContinue
        }
    }
    Write-Host "signed $out"
}
