param(
    [Parameter(Mandatory)][string]$RepoRoot,
    [Parameter(Mandatory)][string]$Dist
)
# Repacks the published Core 12 package with the files this repository overlays on top of it (start scripts with the
# native shader auto-prepare, launcher UI script/lang and docs), for when the upstream engine host is unreachable and
# the engine does not need rebuilding. Uses the release's own package/source ZIP assets; publishes to the same release.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$tag = 'cyberpunk-rdna2-core-12'
$coreLabel = 'Core 12'
$version = '3.1.1'
$zipName = 'cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core12.zip'
$sourceZipName = 'cyberpunk-rdna2-source-v3.1.1-core12.zip'
$launcherZipName = 'cyberpunk-rdna2-launcher-standalone-core12.zip'
$launcherTag = 'cyberpunk-rdna2-launcher-standalone'
$work = Join-Path $env:RUNNER_TEMP 'cyberpunk-rdna2-repack'
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Force $work, $Dist | Out-Null

Write-Host "Downloading $zipName and $sourceZipName from release $tag"
& gh release download $tag --pattern $zipName --pattern $sourceZipName --dir $work --clobber
if ($LASTEXITCODE -ne 0) { throw 'Failed to download the published package assets.' }
$baseZip = Join-Path $work $zipName
$sourceZip = Join-Path $work $sourceZipName
if (-not (Test-Path -LiteralPath $baseZip -PathType Leaf)) { throw "Missing $baseZip" }
if (-not (Test-Path -LiteralPath $sourceZip -PathType Leaf)) { throw "Missing $sourceZip" }

$package = Join-Path $work 'package'
Expand-Archive -LiteralPath $baseZip -DestinationPath $package -Force
if (-not (Test-Path -LiteralPath (Join-Path $package 'victory-amd.exe'))) {
    $inner = Get-ChildItem -LiteralPath $package -Directory | Select-Object -First 1
    if (-not $inner) { throw 'Published package extracted empty.' }
    $package = $inner.FullName
}
if (-not (Test-Path -LiteralPath (Join-Path $package 'victory-amd.exe') -PathType Leaf)) { throw 'victory-amd.exe missing in the published package.' }

# Start-script overlay: native shader auto-prepare before every play, plus the switch list and the shipped
# default settings with the colour grade row.
$scriptsDst = Join-Path $package 'scripts'
if (-not (Test-Path -LiteralPath $scriptsDst -PathType Container)) { throw 'The package has no scripts folder.' }
foreach ($script in 'PLAY_AMD.ps1', 'PREPARE_AMD.ps1', 'ENV_AMD.ps1', 'engine-switches.txt', 'default-settings.ini') {
    $from = Join-Path (Join-Path $RepoRoot 'scripts') $script
    if (Test-Path -LiteralPath $from -PathType Leaf) {
        Copy-Item -LiteralPath $from -Destination (Join-Path $scriptsDst $script) -Force
    }
}

# Launcher script, strings and compiled stub.
$launcherSrc = Join-Path $RepoRoot 'launcher'
$launcherDst = Join-Path $package 'launcher'
if (-not (Test-Path -LiteralPath $launcherDst -PathType Container)) { New-Item -ItemType Directory -Force $launcherDst | Out-Null }
foreach ($sub in 'lang') {
    $from = Join-Path $launcherSrc $sub
    if (-not (Test-Path -LiteralPath $from -PathType Container)) { throw "Missing launcher folder: $from" }
    $to = Join-Path $launcherDst $sub
    if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
    Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
}
Copy-Item -LiteralPath (Join-Path $launcherSrc 'cyberpunk-rdna2-launcher.ps1') -Destination (Join-Path $package 'cyberpunk-rdna2-launcher.ps1') -Force
$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) { $csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) { throw 'csc.exe (.NET Framework 4.x) was not found.' }
$launcherIcon = Join-Path $launcherDst 'assets\icon.ico'
$launcherExe = Join-Path $package 'cyberpunk-rdna2-launcher.exe'
& $csc /nologo /target:winexe /r:System.dll "/win32icon:$launcherIcon" "/out:$launcherExe" (Join-Path $launcherSrc 'cyberpunk-rdna2-launcher.cs')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $launcherExe -PathType Leaf)) { throw 'The cyberpunk-rdna2 launcher stub did not compile.' }

# Docs.
foreach ($doc in 'CYBERPUNK-RDNA2-README.md', 'RT-PRESETS.md', 'FSR-FG-RDNA2.md', 'QUALITY-RDNA2.md', 'LAUNCHER.md', 'BENCHMARK-RECOVERY-UPDATES.md', 'ROLLBACK.md', 'TEST-REPORT.md') {
    $from = Join-Path (Join-Path $RepoRoot 'docs') $doc
    if (Test-Path -LiteralPath $from -PathType Leaf) { Copy-Item -LiteralPath $from -Destination (Join-Path $package $doc) -Force }
}

# Release metadata.
$commit = if ($env:GITHUB_SHA) { [string]$env:GITHUB_SHA } else { 'repack' }
$built = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$releaseInfo = [ordered]@{
    tag = $tag; version = $coreLabel; brand = 'cyberpunk-rdna2'; engine = $version;
    package = $zipName; source_archive = $sourceZipName; commit = $commit; built = $built
}
[IO.File]::WriteAllText((Join-Path $package 'release-info.json'), ($releaseInfo | ConvertTo-Json), [Text.UTF8Encoding]::new($false))

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $Dist $zipName
[IO.Compression.ZipFile]::CreateFromDirectory($package, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)

# Standalone launcher-only ZIP, as package-core.ps1 makes it.
$launcherStage = Join-Path $work 'launcher-standalone'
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
    tag = $tag; version = $coreLabel; brand = 'cyberpunk-rdna2'; engine = $version;
    launcher_archive = $launcherZipName; package = $zipName; commit = $commit; built = $built
}
[IO.File]::WriteAllText((Join-Path $launcherStage 'release-info.json'), ($launcherInfo | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
$launcherZip = Join-Path $Dist $launcherZipName
if (Test-Path -LiteralPath $launcherZip) { Remove-Item -LiteralPath $launcherZip -Force }
[IO.Compression.ZipFile]::CreateFromDirectory($launcherStage, $launcherZip, [IO.Compression.CompressionLevel]::Optimal, $false)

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
    exe_sha256 = $exeSha; commit = $commit
}
[IO.File]::WriteAllText((Join-Path $Dist 'release-meta.json'), ($meta | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Write-Output "ZIP=$zip"
Write-Output "SHA256=$zipSha"
Write-Output "LAUNCHER_ZIP=$launcherZip"
Write-Output "LAUNCHER_SHA256=$launcherSha"
Write-Output "EXE_SHA256=$exeSha"
