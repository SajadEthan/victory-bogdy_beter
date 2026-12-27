param(
    [Parameter(Mandatory)][string]$Upstream,
    [Parameter(Mandatory)][string]$RepoRoot,
    [Parameter(Mandatory)][string]$Dist
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$version = 'v3.1.1'
$tag = 'cyberpunk-rdna2-core-12'
$coreLabel = 'Core 12'
$zipName = 'cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core12.zip'
$sourceZipName = 'cyberpunk-rdna2-source-v3.1.1-core12.zip'
$launcherZipName = 'cyberpunk-rdna2-launcher-standalone-core12.zip'
$work = Join-Path $env:RUNNER_TEMP "cyberpunk-rdna2-package"
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Force $work, $Dist | Out-Null

$artifact = Get-ChildItem -LiteralPath (Join-Path $Upstream 'build\artifacts') -Directory |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $artifact) { throw 'No BUILD_AMD.ps1 artifact found.' }
$exe = Join-Path $artifact.FullName 'victory-amd.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Missing $exe" }

# The official 3.1.1 package supplies D3D12Core, FSR/XeSS DLLs, scripts, menu and
# the untouched game-facing layout. The engine binary and shaders are replaced.
$parts = @(
    "victory-bogdy-$version-windows-x64-x86-64-v3.zip.001",
    "victory-bogdy-$version-windows-x64-x86-64-v3.zip.002",
    "victory-bogdy-$version-windows-x64-x86-64-v3.zip.003",
    "victory-bogdy-$version-windows-x64-x86-64-v3.zip.004"
)
$baseZip = Join-Path $work 'base.zip'
$baseOk = $true
$out = [IO.File]::Create($baseZip)
try {
    foreach ($name in $parts) {
        $path = Join-Path $work $name
        $url = "https://git.victorybogdy.com/victory-bogdy/victory-bogdy/releases/download/$version/$name"
        Write-Host "Downloading $url"
        $downloaded = $false
        $lastError = $null
        for ($attempt = 1; $attempt -le 2 -and -not $downloaded; $attempt++) {
            try {
                Invoke-WebRequest -Uri $url -OutFile $path -UseBasicParsing -TimeoutSec 300
                if (Test-Path -LiteralPath $path -PathType Leaf) { $downloaded = $true }
            } catch {
                $lastError = $_
                if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue }
                Start-Sleep -Seconds (5 * $attempt)
            }
        }
        if (-not $downloaded) {
            Write-Host ("Failed to download " + $url + ": " + $lastError.Exception.Message)
            $baseOk = $false
            break
        }
        $in = [IO.File]::OpenRead($path)
        try { $in.CopyTo($out) } finally { $in.Dispose() }
        Remove-Item -LiteralPath $path -Force
    }
} finally {
    $out.Dispose()
}
if ($baseOk) {
    # The upstream host redirects everything to a web page when it is down; a ZIP starts with PK.
    $probe = [IO.File]::OpenRead($baseZip)
    try {
        $magic = New-Object byte[] 4
        $read = $probe.Read($magic, 0, 4)
    } finally { $probe.Dispose() }
    if ($read -lt 4 -or $magic[0] -ne 0x50 -or $magic[1] -ne 0x4B) {
        Write-Host 'The upstream download did not return a ZIP archive.'
        $baseOk = $false
    }
}
if (-not $baseOk) {
    # Upstream host unreachable: repack from the published package, which already carries the runtime DLLs,
    # scripts, menu and game layout; only the engine binary, the shaders and the overlays are replaced below.
    Remove-Item -LiteralPath $baseZip -Force -ErrorAction SilentlyContinue
    Write-Host "Upstream host unavailable; using the published $zipName from release $tag."
    & gh release download $tag --pattern $zipName --dir $work --clobber
    if ($LASTEXITCODE -ne 0) { throw 'Failed to download the published base package.' }
    $baseZip = Join-Path $work $zipName
    if (-not (Test-Path -LiteralPath $baseZip -PathType Leaf)) { throw "Missing $baseZip" }
}

$package = Join-Path $work 'package'
Expand-Archive -LiteralPath $baseZip -DestinationPath $package -Force
if (-not (Test-Path -LiteralPath (Join-Path $package 'victory-amd.exe'))) {
    $inner = Get-ChildItem -LiteralPath $package -Directory | Select-Object -First 1
    if (-not $inner) { throw 'Base package extracted empty.' }
    $package = $inner.FullName
}

Copy-Item -LiteralPath $exe -Destination (Join-Path $package 'victory-amd.exe') -Force
Copy-Item -LiteralPath (Join-Path $artifact.FullName 'build-info.json') -Destination (Join-Path $package 'build-info.json') -Force
foreach ($set in 'shader-replace', 'shader-replace-amd') {
    $to = Join-Path $package $set
    if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
    Copy-Item -LiteralPath (Join-Path $artifact.FullName $set) -Destination $to -Recurse -Force
}

# cyberpunk-rdna2 start-script overlay: native shader auto-prepare before every play (PLAY/PREPARE/ENV share one
# cache fingerprint, auto-prepare.json in the shader cache folder), plus the switch list and the shipped default
# settings with the colour grade row. The rest of the official scripts stay as shipped.
$scriptsDst = Join-Path $package 'scripts'
if (-not (Test-Path -LiteralPath $scriptsDst -PathType Container)) { throw 'The base package has no scripts folder.' }
foreach ($script in 'PLAY_AMD.ps1', 'PREPARE_AMD.ps1', 'ENV_AMD.ps1', 'engine-switches.txt', 'default-settings.ini') {
    $from = Join-Path (Join-Path $RepoRoot 'scripts') $script
    if (Test-Path -LiteralPath $from -PathType Leaf) {
        Copy-Item -LiteralPath $from -Destination (Join-Path $scriptsDst $script) -Force
    } elseif ($script -notlike '*.txt' -and $script -ne 'default-settings.ini') {
        throw "Missing overlay script: $from"
    }
}

$docs = Join-Path $RepoRoot 'docs'
Copy-Item -LiteralPath (Join-Path $docs 'CYBERPUNK-RDNA2-README.md') -Destination (Join-Path $package 'CYBERPUNK-RDNA2-README.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'RT-PRESETS.md') -Destination (Join-Path $package 'RT-PRESETS.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'FSR-FG-RDNA2.md') -Destination (Join-Path $package 'FSR-FG-RDNA2.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'QUALITY-RDNA2.md') -Destination (Join-Path $package 'QUALITY-RDNA2.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'LAUNCHER.md') -Destination (Join-Path $package 'LAUNCHER.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'BENCHMARK-RECOVERY-UPDATES.md') -Destination (Join-Path $package 'BENCHMARK-RECOVERY-UPDATES.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'ROLLBACK.md') -Destination (Join-Path $package 'ROLLBACK.md') -Force
Copy-Item -LiteralPath (Join-Path $docs 'TEST-REPORT.md') -Destination (Join-Path $package 'TEST-REPORT.md') -Force

$brandCmd = Join-Path $package 'RUN-CYBERPUNK-RDNA2.cmd'
@'
@echo off
setlocal
call "%~dp0PLAY.cmd" %*
exit /b %ERRORLEVEL%
'@ | Set-Content -LiteralPath $brandCmd -Encoding ascii

# cyberpunk-rdna2 desktop launcher: PowerShell WPF UI, generated neon artwork,
# bilingual strings, compiled WinExe stub and the F10 Bogdy Menu theme.
$launcherSrc = Join-Path $RepoRoot 'launcher'
$launcherDst = Join-Path $package 'launcher'
New-Item -ItemType Directory -Force $launcherDst | Out-Null
foreach ($sub in 'assets', 'lang', 'theme') {
    $from = Join-Path $launcherSrc $sub
    if (-not (Test-Path -LiteralPath $from -PathType Container)) { throw "Missing launcher folder: $from" }
    $to = Join-Path $launcherDst $sub
    if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
    Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
}
Copy-Item -LiteralPath (Join-Path $launcherSrc 'cyberpunk-rdna2-launcher.ps1') -Destination (Join-Path $package 'cyberpunk-rdna2-launcher.ps1') -Force
Copy-Item -LiteralPath (Join-Path $launcherSrc 'CYBERPUNK-RDNA2-LAUNCHER.cmd') -Destination (Join-Path $package 'CYBERPUNK-RDNA2-LAUNCHER.cmd') -Force

$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) {
    $csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) { throw 'csc.exe (.NET Framework 4.x) was not found.' }
$launcherIcon = Join-Path $launcherDst 'assets\icon.ico'
$launcherExe = Join-Path $package 'cyberpunk-rdna2-launcher.exe'
& $csc /nologo /target:winexe /r:System.dll "/win32icon:$launcherIcon" "/out:$launcherExe" (Join-Path $launcherSrc 'cyberpunk-rdna2-launcher.cs')
if ($LASTEXITCODE -ne 0) { throw 'The cyberpunk-rdna2 launcher stub did not compile.' }
if (-not (Test-Path -LiteralPath $launcherExe -PathType Leaf)) { throw 'The cyberpunk-rdna2 launcher .exe is missing.' }

$menuFolders = @()
foreach ($rel in @('mods\BogdyMenu', 'mods\BogdyMunu')) {
    $candidate = Join-Path $package $rel
    if (Test-Path -LiteralPath $candidate -PathType Container) { $menuFolders += $candidate }
}
if ($menuFolders.Count -eq 0) {
    throw 'The base package has no Bogdy Menu folder (mods\BogdyMenu).'
}
foreach ($menuFolder in $menuFolders) {
    $themesDir = Join-Path $menuFolder 'themes'
    New-Item -ItemType Directory -Force $themesDir | Out-Null
    Copy-Item -LiteralPath (Join-Path $launcherSrc 'theme\cyberpunk-rdna2.ini') -Destination (Join-Path $themesDir 'cyberpunk-rdna2.ini') -Force
    $themeDir = Join-Path $themesDir 'cyberpunk-rdna2'
    if (Test-Path -LiteralPath $themeDir) { Remove-Item -LiteralPath $themeDir -Recurse -Force }
    New-Item -ItemType Directory -Force $themeDir | Out-Null
    Copy-Item -Path (Join-Path $launcherSrc 'theme\cyberpunk-rdna2\*') -Destination $themeDir -Force
    $modSettings = Join-Path $menuFolder 'settings.ini'
    if (-not (Test-Path -LiteralPath $modSettings -PathType Leaf)) {
        [IO.File]::WriteAllText($modSettings, "theme_file=cyberpunk-rdna2.ini`r`n", [Text.UTF8Encoding]::new($false))
    } else {
        $text = [IO.File]::ReadAllText($modSettings)
        $lines = $text -split "`n"
        $current = ''
        $found = $false
        for ($i = 0; $i -lt $lines.Length; $i++) {
            $line = $lines[$i]
            $plain = $line.TrimEnd("`r")
            if ($plain -match '^\s*theme_file\s*=\s*(.*)$') {
                $current = $Matches[1].Trim()
                $found = $true
            }
        }
        if (-not $found -or $current -eq '' -or $current -eq 'bogdy_neon_rosa.ini' -or $current -eq 'victory_deluxe.ini') {
            Copy-Item -LiteralPath $modSettings -Destination ($modSettings + '.bak-cyberpunk-rdna2') -Force
            $changed = $false
            for ($i = 0; $i -lt $lines.Length; $i++) {
                $line = $lines[$i]
                $hadCr = $line.EndsWith("`r")
                $plain = if ($hadCr) { $line.Substring(0, $line.Length - 1) } else { $line }
                if ($plain -match '^\s*theme_file\s*=') {
                    $cr = if ($hadCr) { "`r" } else { '' }
                    $lines[$i] = 'theme_file=cyberpunk-rdna2.ini' + $cr
                    $changed = $true
                    break
                }
            }
            if (-not $changed) {
                $lines = $lines + @('theme_file=cyberpunk-rdna2.ini', '')
            }
            [IO.File]::WriteAllText($modSettings, ($lines -join "`n"), [Text.UTF8Encoding]::new($false))
        }
    }
    Write-Host "Bogdy Menu theme installed in $menuFolder"
}

# Lightweight launcher entries for the three RX 6800 XT RT presets. Each fixes
# ray_tracing for this launch only; settings.ini is untouched, and the same
# row is available in F10 and in the generated settings schema.
foreach ($rt in @(
    @{ File = 'PLAY-RT-SERIES-S.cmd'; Preset = 'series-s' },
    @{ File = 'PLAY-RT-PS5.cmd'; Preset = 'ps5' },
    @{ File = 'PLAY-RT-PS5-PRO.cmd'; Preset = 'ps5-pro' }
)) {
    $rtCmd = Join-Path $package $rt.File
    @"
@echo off
setlocal
set VICTORY_FORCE_RAY_TRACING=$($rt.Preset)
call "%~dp0PLAY.cmd" %*
exit /b %ERRORLEVEL%
"@ | Set-Content -LiteralPath $rtCmd -Encoding ascii
}

$zip = Join-Path $Dist $zipName
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
$buildInfo = Get-Content -LiteralPath (Join-Path $package 'build-info.json') -Raw | ConvertFrom-Json
$buildCommit = [string]$buildInfo.commit
$releaseInfo = [ordered]@{
    tag = $tag; version = $coreLabel; brand = 'cyberpunk-rdna2'; engine = '3.1.1';
    package = $zipName; source_archive = $sourceZipName; commit = $buildCommit;
    built = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}
[IO.File]::WriteAllText((Join-Path $package 'release-info.json'), ($releaseInfo | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($package, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)

# Standalone launcher-only ZIP: the bare launcher and its UI resources, with no
# engine, game files or scripts. Its Updates tab downloads the full package,
# source archive, standalone launcher and checksums from GitHub Releases.
$launcherStage = Join-Path $work 'launcher-standalone'
if (Test-Path -LiteralPath $launcherStage) { Remove-Item -LiteralPath $launcherStage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $launcherStage | Out-Null
foreach ($item in 'cyberpunk-rdna2-launcher.exe', 'cyberpunk-rdna2-launcher.ps1', 'CYBERPUNK-RDNA2-LAUNCHER.cmd') {
    Copy-Item -LiteralPath (Join-Path $package $item) -Destination (Join-Path $launcherStage $item) -Force
}
foreach ($sub in 'assets', 'lang', 'theme') {
    $destSub = Join-Path $launcherStage ('launcher\' + $sub)
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destSub) | Out-Null
    Copy-Item -LiteralPath (Join-Path $launcherDst $sub) -Destination $destSub -Recurse -Force
}
$launcherInfo = [ordered]@{
    tag = $tag; version = $coreLabel; brand = 'cyberpunk-rdna2'; engine = '3.1.1';
    launcher_archive = $launcherZipName; package = $zipName; commit = $buildCommit;
    built = $releaseInfo['built']
}
[IO.File]::WriteAllText((Join-Path $launcherStage 'release-info.json'), ($launcherInfo | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
$launcherZip = Join-Path $Dist $launcherZipName
if (Test-Path -LiteralPath $launcherZip) { Remove-Item -LiteralPath $launcherZip -Force }
[IO.Compression.ZipFile]::CreateFromDirectory($launcherStage, $launcherZip, [IO.Compression.CompressionLevel]::Optimal, $false)

$sourceZip = Join-Path $Dist $sourceZipName
if (Test-Path -LiteralPath $sourceZip) { Remove-Item -LiteralPath $sourceZip -Force }
$sourceZipGit = $sourceZip -replace '\\', '/'
git -C $Upstream archive --format=zip ("--output=" + $sourceZipGit) HEAD
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $sourceZip -PathType Leaf)) { throw 'Failed to create the source archive from upstream.' }

function Get-Sha256([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
$zipSha = Get-Sha256 $zip
$sourceSha = Get-Sha256 $sourceZip
$launcherSha = Get-Sha256 $launcherZip
$exeSha = Get-Sha256 (Join-Path $package 'victory-amd.exe')
"$zipSha  $zipName`n$sourceSha  $sourceZipName`n$launcherSha  $launcherZipName`n$exeSha  victory-amd.exe" | Set-Content -LiteralPath (Join-Path $Dist 'SHA256SUMS.txt') -Encoding ascii
$meta = [ordered]@{
    tag = $tag; version = $coreLabel; zip = $zipName; zip_sha256 = $zipSha;
    source_zip = $sourceZipName; source_zip_sha256 = $sourceSha;
    launcher_zip = $launcherZipName; launcher_zip_sha256 = $launcherSha;
    exe_sha256 = $exeSha; commit = $buildCommit
}
[IO.File]::WriteAllText((Join-Path $Dist 'release-meta.json'), ($meta | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Write-Output "ZIP=$zip"
Write-Output "SHA256=$zipSha"
Write-Output "SOURCE_ZIP=$sourceZip"
Write-Output "SOURCE_SHA256=$sourceSha"
Write-Output "LAUNCHER_ZIP=$launcherZip"
Write-Output "LAUNCHER_SHA256=$launcherSha"
Write-Output "EXE_SHA256=$exeSha"
