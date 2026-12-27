param(
    [Parameter(Mandatory)][string]$RepoRoot,
    [string]$OutDir = ''
)
# Builds the cyberpunk-rdna2 launcher (C# WPF, .NET Framework 4.x) with the
# .NET Framework csc.exe every Windows 10/11 has. No PowerShell script runs
# at launcher runtime; the compiled exe reads lang/*.json, the XAML layout and
# launcher/assets/* next to it.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$src = Join-Path $RepoRoot 'launcher\src'
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot 'launcher' }
New-Item -ItemType Directory -Force $OutDir | Out-Null
$fw = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319'
if (-not (Test-Path -LiteralPath (Join-Path $fw 'csc.exe') -PathType Leaf)) { $fw = Join-Path $env:SystemRoot 'Microsoft.NET\Framework\v4.0.30319' }
$csc = Join-Path $fw 'csc.exe'
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) { throw 'csc.exe (.NET Framework 4.x) was not found.' }
$refs = New-Object System.Collections.Generic.List[string]
foreach ($dll in 'System.dll', 'System.Core.dll', 'System.Xml.dll', 'System.Web.Extensions.dll', 'System.IO.Compression.dll', 'System.IO.Compression.FileSystem.dll', 'System.Management.dll', 'System.Windows.Forms.dll', 'System.Xaml.dll') {
    $candidate = Join-Path $fw $dll
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $refs.Add("/r:$candidate") }
}
foreach ($dir in @((Join-Path $fw 'WPF'), $fw)) {
    foreach ($dll in 'PresentationFramework.dll', 'PresentationCore.dll', 'WindowsBase.dll') {
        $candidate = Join-Path $dir $dll
        if ((Test-Path -LiteralPath $candidate -PathType Leaf) -and (-not $refs.Contains("/r:$candidate"))) { $refs.Add("/r:$candidate") }
    }
}
foreach ($dll in 'PresentationFramework.dll', 'PresentationCore.dll', 'WindowsBase.dll', 'System.Xaml.dll', 'System.Web.Extensions.dll', 'System.IO.Compression.dll', 'System.IO.Compression.FileSystem.dll', 'System.Management.dll') {
    $matched = @($refs | Where-Object { $_ -like ("*/" + $dll) })
    if ($matched.Count -eq 0) { throw "Required .NET Framework reference not found: $dll" }
}
$sources = @(Get-ChildItem -LiteralPath $src -Filter '*.cs' -File | Sort-Object Name | ForEach-Object { $_.FullName })
if ($sources.Count -eq 0) { throw 'No launcher C# sources found.' }
$exe = Join-Path $OutDir 'cyberpunk-rdna2-launcher.exe'
if (Test-Path -LiteralPath $exe) { Remove-Item -LiteralPath $exe -Force }
$icon = Join-Path $RepoRoot 'launcher\assets\icon.ico'
$cscArgs = @('/nologo', '/target:winexe', '/optimize+', '/utf8output', "/out:$exe")
$cscArgs += $refs.ToArray()
if (Test-Path -LiteralPath $icon -PathType Leaf) { $cscArgs += "/win32icon:$icon" }
$cscArgs += $sources
& $csc @cscArgs
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'The cyberpunk-rdna2 launcher did not compile.' }
$srcXaml = Join-Path $RepoRoot 'launcher\cyberpunk-rdna2-launcher.xaml'
if (-not (Test-Path -LiteralPath $srcXaml -PathType Leaf)) { throw 'launcher\cyberpunk-rdna2-launcher.xaml is missing.' }
$srcFull = (Resolve-Path -LiteralPath $srcXaml).Path
$outRoot = (Resolve-Path -LiteralPath $OutDir).Path
$outFull = Join-Path $outRoot 'cyberpunk-rdna2-launcher.xaml'
if ($srcFull -ne $outFull) { Copy-Item -LiteralPath $srcFull -Destination $outFull -Force }
Write-Output "LAUNCHER_EXE=$exe"
