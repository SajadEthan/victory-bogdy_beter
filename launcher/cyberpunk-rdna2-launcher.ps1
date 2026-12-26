param(
    [switch]$SelfTest,
    [string]$Root = ''
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:Brand = 'cyberpunk-rdna2'
$script:VersionLabel = 'Core 5'
$script:LocalAppData = [Environment]::GetFolderPath('LocalApplicationData')
$script:Lang = 'en'
$script:Strings = @{}
$script:BuildRoot = ''

function Update-StatePaths {
    $script:StateDir = Join-Path $script:LocalAppData 'VIctoryBogdy\cyberpunk-rdna2-launcher'
    $script:BackupDir = Join-Path $script:StateDir 'backups'
    $script:ConfigPath = Join-Path $script:StateDir 'config.json'
    $script:LogPath = Join-Path $script:StateDir 'launcher.log'
}
Update-StatePaths

function Resolve-LauncherRoot([string]$Given) {
    if (-not [string]::IsNullOrWhiteSpace($Given)) { return (Resolve-Path -LiteralPath $Given).Path }
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scripts\PLAY_AMD.ps1') -PathType Leaf) { return $PSScriptRoot }
    $parent = Split-Path -Parent $PSScriptRoot
    if ($parent -and (Test-Path -LiteralPath (Join-Path $parent 'scripts\PLAY_AMD.ps1') -PathType Leaf)) { return $parent }
    return $PSScriptRoot
}
$script:BuildRoot = Resolve-LauncherRoot $Root
$script:LauncherDir = Join-Path $script:BuildRoot 'launcher'
if (-not (Test-Path -LiteralPath (Join-Path $script:LauncherDir 'lang') -PathType Container)) {
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'lang') -PathType Container) {
        $script:LauncherDir = $PSScriptRoot
    }
}
$script:AssetDir = Join-Path $script:LauncherDir 'assets'
$script:LangDir = Join-Path $script:LauncherDir 'lang'
$script:ThemeSource = Join-Path $script:LauncherDir 'theme\cyberpunk-rdna2.ini'

function T([string]$Key) {
    if ($script:Strings.ContainsKey($Key)) { return [string]$script:Strings[$Key] }
    return $Key
}

function Read-LanguageFile([string]$Code) {
    $file = Join-Path $script:LangDir ($Code + '.json')
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing language file: $file" }
    $text = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
    $obj = $text | ConvertFrom-Json
    $map = @{}
    foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = [string]$p.Value }
    return $map
}

function Load-Language([string]$Code) {
    if ($Code -ne 'fa') { $Code = 'en' }
    $script:Lang = $Code
    $script:Strings = Read-LanguageFile $Code
}

function Read-LauncherConfig {
    $cfg = @{ language = ''; gameDir = '' }
    if (Test-Path -LiteralPath $script:ConfigPath -PathType Leaf) {
        try {
            $raw = [IO.File]::ReadAllText($script:ConfigPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($raw.PSObject.Properties.Name -contains 'language') { $cfg.language = [string]$raw.language }
            if ($raw.PSObject.Properties.Name -contains 'gameDir') { $cfg.gameDir = [string]$raw.gameDir }
        } catch { }
    }
    return $cfg
}

function Write-LauncherConfig([hashtable]$Cfg) {
    New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null
    $json = [ordered]@{ language = [string]$Cfg.language; gameDir = [string]$Cfg.gameDir } | ConvertTo-Json
    [IO.File]::WriteAllText($script:ConfigPath, $json, [Text.UTF8Encoding]::new($false))
}

function Append-LauncherLog([string]$Line) {
    try {
        New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null
        $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        [IO.File]::AppendAllText($script:LogPath, "[$stamp] $Line`r`n", [Text.UTF8Encoding]::new($false))
    } catch { }
}

function Test-GameFolder([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return $false }
    return (Test-Path -LiteralPath (Join-Path $Path 'game_scarlett_master.exe') -PathType Leaf)
}

function Resolve-SettingsPath([string]$LocalAppData) {
    $data = Join-Path $LocalAppData 'VIctoryBogdy\data'
    $preferred = Join-Path $data '7952987A\settings.ini'
    if (Test-Path -LiteralPath $preferred -PathType Leaf) { return $preferred }
    if (Test-Path -LiteralPath $data -PathType Container) {
        $found = Get-ChildItem -LiteralPath $data -Directory -ErrorAction SilentlyContinue |
            ForEach-Object { Join-Path $_.FullName 'settings.ini' } |
            Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
            Select-Object -First 1
        if ($found) { return $found }
    }
    return $preferred
}

function Find-GameFolder([string]$LauncherRoot, [string]$Saved) {
    $candidates = New-Object System.Collections.Generic.List[string]
    $add = { param($p) if (-not [string]::IsNullOrWhiteSpace($p)) { $q = $p.Trim().Trim('"'); if ($q -and -not $candidates.Contains($q)) { $candidates.Add($q) } } }
    & $add $Saved
    if ($env:VICTORY_GAME_DIR) { & $add $env:VICTORY_GAME_DIR }
    $gameFolderFile = Join-Path $LauncherRoot 'game-folder.txt'
    if (Test-Path -LiteralPath $gameFolderFile -PathType Leaf) {
        try { & $add ([IO.File]::ReadAllText($gameFolderFile).Trim()) } catch { }
    }
    $official = Join-Path $script:LocalAppData 'VIctoryBogdy\launcher\config.json'
    if (Test-Path -LiteralPath $official -PathType Leaf) {
        try {
            $saved = [IO.File]::ReadAllText($official, [Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($saved.PSObject.Properties.Name -contains 'game_dir') { & $add ([string]$saved.game_dir) }
        } catch { }
    }
    & $add $LauncherRoot
    $parent = Split-Path -Parent $LauncherRoot
    if ($parent) { & $add $parent }
    $common = @()
    foreach ($drive in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Za-z]:\\$' })) {
        $d = $drive.Root.TrimEnd('\')
        $common += @(
            "$d\Cyberpunk 2077", "$d\Cyberpunk2077", "$d\Games\Cyberpunk 2077", "$d\Games\Cyberpunk2077",
            "$d\Games", "$d\Game", "$d\Program Files\Epic Games\Cyberpunk2077",
            "$d\Program Files (x86)\Steam\steamapps\common\Cyberpunk 2077",
            "$d\SteamLibrary\steamapps\common\Cyberpunk 2077"
        )
    }
    foreach ($c in $common) { & $add $c }
    foreach ($c in $candidates) {
        if (Test-GameFolder $c) { return $c }
    }
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Container) {
            try {
                $children = Get-ChildItem -LiteralPath $c -Directory -ErrorAction SilentlyContinue | Select-Object -First 40
                foreach ($child in $children) {
                    if ((Split-Path -Leaf $child.FullName) -match 'cyberpunk|game') {
                        if (Test-GameFolder $child.FullName) { return $child.FullName }
                    }
                }
            } catch { }
        }
    }
    return ''
}

function Read-IniValues([string]$Path) {
    $values = @{}
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $values }
    $lines = [IO.File]::ReadAllText($Path) -split "`n"
    foreach ($raw in $lines) {
        $line = $raw.Trim()
        if (-not $line -or $line.StartsWith('#') -or $line.StartsWith(';') -or $line -match '^\[.+\]$') { continue }
        $eq = $line.IndexOf('=')
        if ($eq -lt 1) { continue }
        $key = $line.Substring(0, $eq).Trim()
        $val = $line.Substring($eq + 1).Trim()
        $commentAt = -1
        $hashAt = $val.IndexOf('#')
        $semiAt = $val.IndexOf(';')
        if ($hashAt -ge 0) { $commentAt = $hashAt }
        if ($semiAt -ge 0 -and ($commentAt -lt 0 -or $semiAt -lt $commentAt)) { $commentAt = $semiAt }
        if ($commentAt -ge 0) { $val = $val.Substring(0, $commentAt).Trim() }
        if ($key) { $values[$key] = $val }
    }
    return $values
}

function Backup-SettingsFile([string]$SettingsPath, [string]$BackupDir) {
    if (-not (Test-Path -LiteralPath $SettingsPath -PathType Leaf)) { return $null }
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $name = "settings-$stamp.ini"
    $dest = Join-Path $BackupDir $name
    $n = 1
    while (Test-Path -LiteralPath $dest -PathType Leaf) {
        $dest = Join-Path $BackupDir ("settings-$stamp-$n.ini")
        $n++
    }
    Copy-Item -LiteralPath $SettingsPath -Destination $dest -Force
    return $dest
}

function Update-SettingsFile([string]$SettingsPath, [hashtable]$Updates, [string]$BackupDir) {
    $backup = Backup-SettingsFile $SettingsPath $BackupDir
    $parent = Split-Path -Parent $SettingsPath
    if ($parent -and -not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    if (Test-Path -LiteralPath $SettingsPath -PathType Leaf) {
        $text = [IO.File]::ReadAllText($SettingsPath)
    } else {
        $text = "[picture]`r`n"
    }
    $lines = $text -split "`n"
    $found = @{}
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]
        $hadCr = $line.EndsWith("`r")
        if ($hadCr) { $line = $line.Substring(0, $line.Length - 1) }
        $trim = $line.Trim()
        if (-not $trim -or $trim.StartsWith(';') -or $trim.StartsWith('#') -or $trim -match '^\[.+\]$') { continue }
        $eq = $line.IndexOf('=')
        if ($eq -lt 1) { continue }
        $key = $line.Substring(0, $eq).Trim()
        if (-not $Updates.ContainsKey($key)) { continue }
        $after = $line.Substring($eq + 1)
        $commentAt = -1
        $hashAt = $after.IndexOf('#')
        $semiAt = $after.IndexOf(';')
        if ($hashAt -ge 0) { $commentAt = $hashAt }
        if ($semiAt -ge 0 -and ($commentAt -lt 0 -or $semiAt -lt $commentAt)) { $commentAt = $semiAt }
        $newLine = $line.Substring(0, $eq + 1) + ' ' + [string]$Updates[$key]
        if ($commentAt -ge 0) { $newLine += ' ' + $after.Substring($commentAt) }
        if ($hadCr) { $newLine += "`r" }
        $lines[$i] = $newLine
        $found[$key] = $true
    }
    $missing = @()
    foreach ($key in $Updates.Keys) {
        if (-not $found.ContainsKey($key)) { $missing += "$key = $($Updates[$key])" }
    }
    if ($missing.Count -gt 0) {
        $pictureAt = -1
        for ($i = 0; $i -lt $lines.Length; $i++) {
            if ($lines[$i].Trim() -eq '[picture]') { $pictureAt = $i; break }
        }
        $out = New-Object System.Collections.Generic.List[string]
        if ($pictureAt -lt 0) {
            foreach ($line in $lines) { $out.Add($line) }
            if ($out.Count -gt 0 -and $out[$out.Count - 1].Trim() -ne '') { $out.Add("`r") }
            $out.Add("[picture]`r")
            foreach ($row in $missing) { $out.Add("$row`r") }
        } else {
            $insertAt = $lines.Length
            for ($i = $pictureAt + 1; $i -lt $lines.Length; $i++) {
                if ($lines[$i].Trim() -match '^\[.+\]$') { $insertAt = $i; break }
            }
            for ($i = 0; $i -lt $insertAt; $i++) { $out.Add($lines[$i]) }
            foreach ($row in $missing) { $out.Add("$row`r") }
            for ($i = $insertAt; $i -lt $lines.Length; $i++) { $out.Add($lines[$i]) }
        }
        $lines = $out.ToArray()
    }
    $tmp = "$SettingsPath.cyberpunk.tmp"
    [IO.File]::WriteAllText($tmp, ($lines -join "`n"), [Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $tmp -Destination $SettingsPath -Force
    return $backup
}

function Restore-SettingsFile([string]$SettingsPath, [string]$BackupFile, [string]$BackupDir) {
    if (-not (Test-Path -LiteralPath $BackupFile -PathType Leaf)) { throw "Backup not found: $BackupFile" }
    $safety = Backup-SettingsFile $SettingsPath $BackupDir
    $parent = Split-Path -Parent $SettingsPath
    if ($parent -and -not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    Copy-Item -LiteralPath $BackupFile -Destination $SettingsPath -Force
    return $safety
}

function Initialize-CyberTheme([string]$LauncherRoot) {
    $folders = @()
    foreach ($name in @('BogdyMenu', 'BogdyMunu')) {
        $candidate = Join-Path $LauncherRoot ('mods\' + $name)
        if (Test-Path -LiteralPath $candidate -PathType Container) { $folders += $candidate }
    }
    $result = 'missing'
    foreach ($mods in $folders) {
        $theme = Join-Path $mods 'themes\cyberpunk-rdna2.ini'
        $settings = Join-Path $mods 'settings.ini'
        if (-not (Test-Path -LiteralPath $theme -PathType Leaf)) {
            continue
        }
        if (-not (Test-Path -LiteralPath $settings -PathType Leaf)) {
            $newSettings = "theme_file=cyberpunk-rdna2.ini`r`n"
            [IO.File]::WriteAllText($settings, $newSettings, [Text.UTF8Encoding]::new($false))
            $result = 'applied'
            continue
        }
        $vals = Read-IniValues $settings
        $current = ''
        if ($vals.ContainsKey('theme_file')) { $current = [string]$vals['theme_file'] }
        if ($current -eq 'cyberpunk-rdna2.ini') {
            if ($result -eq 'missing') { $result = 'already' }
            continue
        }
        if ($current -ne '' -and $current -ne 'bogdy_neon_rosa.ini' -and $current -ne 'victory_deluxe.ini') {
            if ($result -eq 'missing') { $result = 'kept' }
            continue
        }
        $text = [IO.File]::ReadAllText($settings)
        $lines = $text -split "`n"
        $updated = $false
        for ($i = 0; $i -lt $lines.Length; $i++) {
            $line = $lines[$i]
            $hadCr = $line.EndsWith("`r")
            $plain = if ($hadCr) { $line.Substring(0, $line.Length - 1) } else { $line }
            if ($plain.Trim() -match '^theme_file\s*=') {
                $cr = if ($hadCr) { "`r" } else { '' }
                $lines[$i] = 'theme_file=cyberpunk-rdna2.ini' + $cr
                $updated = $true
            }
        }
        if (-not $updated) {
            if ($lines.Length -gt 0 -and $lines[$lines.Length - 1] -eq '') {
                $lines[$lines.Length - 1] = 'theme_file=cyberpunk-rdna2.ini' + "`r"
            } else {
                $extra = @('theme_file=cyberpunk-rdna2.ini' + "`r", '')
                $lines = $lines + $extra
            }
        }
        $backup = "$settings.bak-cyberpunk-rdna2"
        if (-not (Test-Path -LiteralPath $backup)) {
            Copy-Item -LiteralPath $settings -Destination $backup -Force
        }
        $tmp = "$settings.cyberpunk.tmp"
        [IO.File]::WriteAllText($tmp, ($lines -join "`n"), [Text.UTF8Encoding]::new($false))
        Move-Item -LiteralPath $tmp -Destination $settings -Force
        $result = 'applied'
    }
    return $result
}

function Find-PwshPath([string]$LauncherRoot) {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($var in @('ProgramW6432', 'ProgramFiles', 'ProgramFiles(x86)')) {
        $dir = [Environment]::GetEnvironmentVariable($var)
        if ($dir) {
            $candidates.Add((Join-Path $dir 'PowerShell\7\pwsh.exe'))
            if ($var -eq 'ProgramFiles(x86)') { $candidates.Add((Join-Path $dir 'PowerShell\7\pwsh.exe')) }
        }
    }
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'Programs\PowerShell\7\pwsh.exe'))
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'Microsoft\PowerShell\7\pwsh.exe'))
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'VIctoryBogdy\launcher\PowerShell-7.7.1-win-x64\pwsh.exe'))
    }
    $cmd = Get-Command pwsh.exe -ErrorAction SilentlyContinue
    if ($cmd) { $candidates.Add($cmd.Source) }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { return $c }
    }
    return $null
}

function Ensure-PwshPath([string]$LauncherRoot) {
    $found = Find-PwshPath $LauncherRoot
    if ($found) { return $found }
    $deps = Join-Path $LauncherRoot 'scripts\START_DEPS_PS51.ps1'
    if (-not (Test-Path -LiteralPath $deps -PathType Leaf)) { return $null }
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps -PathType Leaf)) { return $null }
    $out = Join-Path ([IO.Path]::GetTempPath()) ('cyberpunk-pwsh-' + [guid]::NewGuid().ToString('N') + '.txt')
    $arg = '-NoProfile -ExecutionPolicy Bypass -File "' + $deps + '" -Root "' + $LauncherRoot + '" -PwshOut "' + $out + '" -Language en'
    try {
        $p = Start-Process -FilePath $ps -ArgumentList $arg -WindowStyle Hidden -PassThru
        $p.WaitForExit()
    } catch { }
    $result = $null
    if (Test-Path -LiteralPath $out -PathType Leaf) {
        try { $result = ([IO.File]::ReadAllText($out)).Trim() } catch { }
        Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
    }
    if ($result -and (Test-Path -LiteralPath $result -PathType Leaf)) { return $result }
    return $null
}

$script:SettingDefs = @(
    @{ Key = 'upscaler'; Section = 'upscale'; Label = 'upscaler'; Desc = 'desc_upscaler'; Choices = @('default', 'fsr', 'xess') },
    @{ Key = 'fsr_version'; Section = 'upscale'; Label = 'fsr_version'; Desc = 'desc_fsr_version'; Choices = @('default', '4', '3.1') },
    @{ Key = 'upscaler_mode'; Section = 'upscale'; Label = 'upscaler_mode'; Desc = 'desc_upscaler_mode'; Choices = @('default', 'native', 'ultra quality', 'high quality', 'quality', 'balanced', 'performance', 'ultra performance') },
    @{ Key = 'upscaler_sharpening'; Section = 'upscale'; Label = 'upscaler_sharpening'; Desc = 'desc_upscaler_sharpening'; Choices = @('default', 'off', '0.1', '0.2', '0.3', '0.4', '0.5', '0.6', '0.7', '0.8', '0.9', '1') },
    @{ Key = 'frame_generation'; Section = 'upscale'; Label = 'frame_generation'; Desc = 'desc_frame_generation'; Choices = @('default', 'off', '2x', '3x', '4x', '6x') },
    @{ Key = 'frame_generator'; Section = 'upscale'; Label = 'frame_generator'; Desc = 'desc_frame_generator'; Choices = @('default', 'fsr', 'xess', 'bogdy', 'dlss') },
    @{ Key = 'fsr_hudless'; Section = 'upscale'; Label = 'fsr_hudless'; Desc = 'desc_fsr_hudless'; Choices = @('default', 'on', 'off') },
    @{ Key = 'ray_tracing'; Section = 'quality'; Label = 'ray_tracing'; Desc = 'desc_ray_tracing'; Choices = @('default', 'off', 'lite', 'full', 'series-s', 'ps5', 'ps5-pro') },
    @{ Key = 'image_preset'; Section = 'quality'; Label = 'image_preset'; Desc = 'desc_image_preset'; Choices = @('default', 'off', 'clarity', 'clarity-trees', 'highest') },
    @{ Key = 'texture_detail'; Section = 'quality'; Label = 'texture_detail'; Desc = 'desc_texture_detail'; Choices = @('default', 'full', '1 level down', '2 levels down') },
    @{ Key = 'motion_blur'; Section = 'quality'; Label = 'motion_blur'; Desc = 'desc_motion_blur'; Choices = @('default', 'off', 'on') },
    @{ Key = 'anisotropy'; Section = 'quality'; Label = 'anisotropy'; Desc = 'desc_anisotropy'; Choices = @('default', '2x', '4x', '8x', '16x') }
)

$script:Presets = [ordered]@{
    'series-s' = @{
        LabelKey = 'preset_series_s'; DescKey = 'preset_series_s_desc';
        Values = [ordered]@{
            ray_tracing = 'series-s'; image_preset = 'clarity'; upscaler = 'fsr'; fsr_version = '4';
            upscaler_mode = 'balanced'; upscaler_sharpening = '0.2'; frame_generation = '2x'; frame_generator = 'fsr';
            fsr_hudless = 'on'; texture_detail = '1 level down'; motion_blur = 'off'; anisotropy = '16x'
        }
    }
    'ps5' = @{
        LabelKey = 'preset_ps5'; DescKey = 'preset_ps5_desc';
        Values = [ordered]@{
            ray_tracing = 'ps5'; image_preset = 'highest'; upscaler = 'fsr'; fsr_version = '4';
            upscaler_mode = 'quality'; upscaler_sharpening = '0.2'; frame_generation = '2x'; frame_generator = 'fsr';
            fsr_hudless = 'on'; texture_detail = 'full'; motion_blur = 'off'; anisotropy = '16x'
        }
    }
    'ps5-pro' = @{
        LabelKey = 'preset_ps5_pro'; DescKey = 'preset_ps5_pro_desc';
        Values = [ordered]@{
            ray_tracing = 'ps5-pro'; image_preset = 'highest'; upscaler = 'fsr'; fsr_version = '4';
            upscaler_mode = 'ultra quality'; upscaler_sharpening = '0.2'; frame_generation = '2x'; frame_generator = 'fsr';
            fsr_hudless = 'on'; texture_detail = 'full'; motion_blur = 'off'; anisotropy = '16x'
        }
    }
}

function Get-ChoiceLabelKey([string]$Value) {
    switch -CaseSensitive ($Value) {
        'default' { return 'value_default' }
        'off' { return 'value_off' }
        'on' { return 'value_on' }
        'full' { return 'value_full' }
        'lite' { return 'value_lite' }
        'clarity' { return 'value_clarity' }
        'clarity-trees' { return 'value_clarity_trees' }
        'highest' { return 'value_highest' }
        'series-s' { return 'value_series_s' }
        'ps5' { return 'value_ps5' }
        'ps5-pro' { return 'value_ps5_pro' }
        'ultra quality' { return 'value_ultra_quality' }
        'high quality' { return 'value_high_quality' }
        'quality' { return 'value_quality' }
        'balanced' { return 'value_balanced' }
        'performance' { return 'value_performance' }
        'ultra performance' { return 'value_ultra_performance' }
        'native' { return 'value_native' }
        '1 level down' { return 'value_1_level_down' }
        '2 levels down' { return 'value_2_levels_down' }
        'fsr' { return 'value_fsr' }
        'xess' { return 'value_xess' }
        'bogdy' { return 'value_bogdy' }
        'dlss' { return 'value_dlss' }
        '2x' { return 'value_2x' }
        '3x' { return 'value_3x' }
        '4x' { return 'value_4x' }
        '6x' { return 'value_6x' }
    }
    return $null
}

function Format-Choice([string]$Value) {
    $key = Get-ChoiceLabelKey $Value
    if ($key) { return (T $key) }
    return $Value
}

function Invoke-SelfTest {
    $script:BuildRoot = Resolve-LauncherRoot $Root
    $script:LauncherDir = Join-Path $script:BuildRoot 'launcher'
    if (-not (Test-Path -LiteralPath (Join-Path $script:LauncherDir 'lang') -PathType Container)) { $script:LauncherDir = $PSScriptRoot }
    $script:AssetDir = Join-Path $script:LauncherDir 'assets'
    $script:LangDir = Join-Path $script:LauncherDir 'lang'
    $script:ThemeSource = Join-Path $script:LauncherDir 'theme\cyberpunk-rdna2.ini'
    $tempBase = Join-Path ([IO.Path]::GetTempPath()) ('cyberpunk-rdna2-selftest-' + [guid]::NewGuid().ToString('N'))
    $script:LocalAppData = $tempBase
    Update-StatePaths
    New-Item -ItemType Directory -Force -Path $script:LocalAppData | Out-Null
    try {
        $en = Read-LanguageFile 'en'
        $fa = Read-LanguageFile 'fa'
        if ($en.Count -lt 50) { throw 'too few English strings' }
        foreach ($k in $en.Keys) { if (-not $fa.ContainsKey($k)) { throw "fa.json missing key: $k" } }
        foreach ($k in $fa.Keys) { if (-not $en.ContainsKey($k)) { throw "en.json missing key: $k" } }
        Load-Language 'en'
        if ((T 'app_title') -notmatch 'cyberpunk-rdna2') { throw 'app title branding' }

        if (-not (Test-Path -LiteralPath $script:ThemeSource -PathType Leaf)) { throw 'theme ini missing' }
        $themeText = [IO.File]::ReadAllText($script:ThemeSource, [Text.Encoding]::UTF8)
        foreach ($needle in @('name = cyberpunk-rdna2', 'logo_image', 'banner_image', 'background_image', 'selection_image', 'particles', 'particle_area', 'particle_count', 'animation_fps', 'menu_radius', 'select_style', 'notify_color', 'search_color', 'toggle_on_color', 'slider_fill_left', 'badge_new', 'footer_top', 'desc_color', 'crumb_color', 'title_bar')) {
            if ($themeText -notmatch [regex]::Escape($needle)) { throw "theme missing: $needle" }
        }
        foreach ($asset in @('logo.png', 'icon.ico', 'icon.png', 'banner.jpg', 'background.jpg', 'select.png')) {
            if (-not (Test-Path -LiteralPath (Join-Path $script:AssetDir $asset) -PathType Leaf)) { throw "asset missing: $asset" }
        }

        $game = Join-Path $tempBase 'game'
        New-Item -ItemType Directory -Force -Path $game | Out-Null
        if (Test-GameFolder $game) { throw 'empty folder accepted as game folder' }
        [IO.File]::WriteAllText((Join-Path $game 'game_scarlett_master.exe'), 'stub')
        if (-not (Test-GameFolder $game)) { throw 'valid game folder rejected' }

        $dataDir = Join-Path $script:LocalAppData 'VIctoryBogdy\data\7952987A'
        New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
        $settings = Join-Path $dataDir 'settings.ini'
        if ((Resolve-SettingsPath $script:LocalAppData) -ne $settings) { throw 'settings path resolve' }
        [IO.File]::WriteAllText($settings, "[picture]`r`nupscaler = xess ; keep comment`r`n# keep`r`nresolution = 2560x1440`r`n")
        $backup = Update-SettingsFile $settings @{ upscaler = 'fsr'; ray_tracing = 'ps5'; motion_blur = 'off' } $script:BackupDir
        if (-not $backup -or -not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'settings backup not created' }
        $vals = Read-IniValues $settings
        if ($vals['upscaler'] -ne 'fsr') { throw "settings update upscaler: $($vals['upscaler'])" }
        if ($vals['ray_tracing'] -ne 'ps5') { throw 'settings update ray_tracing' }
        if ($vals['resolution'] -ne '2560x1440') { throw 'settings update preserved row' }
        $afterText = [IO.File]::ReadAllText($settings)
        if ($afterText -notmatch '# keep') { throw 'settings comments not preserved' }
        $backups = @(Get-ChildItem -LiteralPath $script:BackupDir -Filter 'settings-*.ini' -File | Sort-Object LastWriteTime -Descending)
        if ($backups.Count -lt 1) { throw 'backup list empty' }
        $safety = Restore-SettingsFile $settings $backups[0].FullName $script:BackupDir
        $restored = Read-IniValues $settings
        if ($restored['upscaler'] -ne 'xess') { throw 'restore failed' }

        foreach ($def in $script:SettingDefs) {
            foreach ($choice in $def.Choices) {
                if ($choice -eq 'default') { continue }
                if ([string]::IsNullOrWhiteSpace($choice)) { throw "empty choice for $($def.Key)" }
            }
        }
        foreach ($name in $script:Presets.Keys) {
            $preset = $script:Presets[$name]
            foreach ($key in $preset.Values.Keys) {
                $def = $script:SettingDefs | Where-Object { $_.Key -eq $key } | Select-Object -First 1
                if (-not $def) { throw "preset $name has unknown key $key" }
                if ($def.Choices -notcontains [string]$preset.Values[$key]) { throw "preset $name value not allowed: $key=$($preset.Values[$key])" }
            }
        }

        $themeRoot = Join-Path $tempBase 'theme-root'
        $mods = Join-Path $themeRoot 'mods\BogdyMenu'
        New-Item -ItemType Directory -Force -Path (Join-Path $mods 'themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $mods 'themes\cyberpunk-rdna2.ini'), $themeText)
        [IO.File]::WriteAllText((Join-Path $mods 'settings.ini'), "language=en-US`r`ntheme_file=bogdy_neon_rosa.ini`r`n")
        if ((Initialize-CyberTheme $themeRoot) -ne 'applied') { throw 'theme default not applied' }
        if ((Read-IniValues (Join-Path $mods 'settings.ini'))['theme_file'] -ne 'cyberpunk-rdna2.ini') { throw 'theme default row' }
        if ((Initialize-CyberTheme $themeRoot) -ne 'already') { throw 'theme default idempotent' }
        [IO.File]::WriteAllText((Join-Path $mods 'settings.ini'), "theme_file=midnight_gold.ini`r`n")
        if ((Initialize-CyberTheme $themeRoot) -ne 'kept') { throw 'chosen theme overwritten' }
        $legacyRoot = Join-Path $tempBase 'theme-legacy'
        $legacyMods = Join-Path $legacyRoot 'mods\BogdyMunu'
        New-Item -ItemType Directory -Force -Path (Join-Path $legacyMods 'themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $legacyMods 'themes\cyberpunk-rdna2.ini'), $themeText)
        [IO.File]::WriteAllText((Join-Path $legacyMods 'settings.ini'), "theme_file=bogdy_neon_rosa.ini`r`n")
        if ((Initialize-CyberTheme $legacyRoot) -ne 'applied') { throw 'legacy theme folder fallback' }
        $seedRoot = Join-Path $tempBase 'theme-seed'
        $seedMods = Join-Path $seedRoot 'mods\BogdyMenu'
        New-Item -ItemType Directory -Force -Path (Join-Path $seedMods 'themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $seedMods 'themes\cyberpunk-rdna2.ini'), $themeText)
        if ((Initialize-CyberTheme $seedRoot) -ne 'applied') { throw 'theme seed without settings.ini' }
        if ((Read-IniValues (Join-Path $seedMods 'settings.ini'))['theme_file'] -ne 'cyberpunk-rdna2.ini') { throw 'theme seed row' }

        Write-Host 'cyberpunk-rdna2 launcher self-test OK'
    } finally {
        Remove-Item -LiteralPath $tempBase -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($SelfTest) {
    try {
        Invoke-SelfTest
        exit 0
    } catch {
        Write-Error ("SELFTEST FAILED: " + $_.Exception.Message)
        exit 1
    }
}

# ---------------------------------------------------------------------------
# WPF launcher UI
# ---------------------------------------------------------------------------
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml
Add-Type -AssemblyName System.Windows.Forms

$script:Config = Read-LauncherConfig
if ($script:Config.language -ne 'fa' -and $script:Config.language -ne 'en') {
    $ui = [System.Globalization.CultureInfo]::CurrentUICulture
    if ($ui -and $ui.TwoLetterISOLanguageName -eq 'fa') { $script:Config.language = 'fa' } else { $script:Config.language = 'en' }
}
Load-Language $script:Config.language
$script:SettingsPath = Resolve-SettingsPath $script:LocalAppData
$script:GameDir = Find-GameFolder $script:BuildRoot $script:Config.gameDir
if ($script:GameDir) { $script:Config.gameDir = $script:GameDir; try { Write-LauncherConfig $script:Config } catch { } }
$script:UiValues = @{}
$script:DefsByKey = @{}
$script:UiValueBlocks = @{}
$script:RowLabels = @{}
$script:TextItems = New-Object System.Collections.Generic.List[object]
$script:Backups = @()
$script:BackupIndex = 0
$script:ActiveProcess = $null
$script:ActiveMode = ''
$script:ActiveOut = ''
$script:ActiveErr = ''
$script:OutOffset = 0
$script:ErrOffset = 0
$script:AnimTick = 0
$script:SunGlow = $null
$script:NeonLine = $null
$script:AnimTimer = $null
$script:ProcTimer = $null
$script:StatusDirty = $false
$script:LogText = ''
$script:LangButtons = @{}
$script:ScanLines = New-Object System.Collections.Generic.List[object]
$script:Particles = New-Object System.Collections.Generic.List[object]

function New-HexBrush([string]$Hex) {
    $converter = New-Object System.Windows.Media.BrushConverter
    return $converter.ConvertFromString($Hex)
}

foreach ($def in $script:SettingDefs) { $script:DefsByKey[$def.Key] = $def }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        x:Name="MainWindow" Title="cyberpunk-rdna2 Launcher"
        Width="1180" Height="720" WindowStartupLocation="CenterScreen"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" ShowInTaskbar="True" FontFamily="Segoe UI"
        UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style x:Key="NeonButton" TargetType="Button">
      <Setter Property="Background" Value="#160A28"/>
      <Setter Property="Foreground" Value="#F7F2FF"/>
      <Setter Property="BorderBrush" Value="#FF2EA6"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="10,5"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" CornerRadius="4" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                    Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="BorderBrush" Value="#5CE8FF"/>
                <Setter TargetName="bd" Property="Background" Value="#2A1044"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#FF2EA6"/>
                <Setter TargetName="bd" Property="Foreground" Value="#08040F"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.38"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="MiniButton" TargetType="Button" BasedOn="{StaticResource NeonButton}">
      <Setter Property="Width" Value="30"/>
      <Setter Property="Height" Value="26"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
    <Style x:Key="PresetButton" TargetType="Button" BasedOn="{StaticResource NeonButton}">
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="Height" Value="30"/>
      <Setter Property="Padding" Value="10,4"/>
    </Style>
    <Style x:Key="GlassPanel" TargetType="Border">
      <Setter Property="Background" Value="#B80B0618"/>
      <Setter Property="BorderBrush" Value="#66A85CFF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="9"/>
      <Setter Property="Padding" Value="10"/>
    </Style>
    <Style x:Key="SectionHeader" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Foreground" Value="#5CE8FF"/>
      <Setter Property="Margin" Value="0,0,0,5"/>
    </Style>
    <Style x:Key="SmallText" TargetType="TextBlock">
      <Setter Property="FontSize" Value="10.5"/>
      <Setter Property="Foreground" Value="#B9A7CC"/>
      <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
    </Style>
  </Window.Resources>
  <Border x:Name="OuterFrame" CornerRadius="14" BorderThickness="1.5" BorderBrush="#FF2EA6" Background="#F205030B">
    <Border.Effect>
      <DropShadowEffect Color="#FF2EA6" BlurRadius="26" ShadowDepth="0" Opacity="0.55"/>
    </Border.Effect>
    <Grid ClipToBounds="True">
      <Canvas x:Name="BgCanvas" ClipToBounds="True"/>
      <Rectangle IsHitTestVisible="False">
        <Rectangle.Fill>
          <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#9905030B" Offset="0"/>
            <GradientStop Color="#5512082A" Offset="0.48"/>
            <GradientStop Color="#CC05030B" Offset="1"/>
          </LinearGradientBrush>
        </Rectangle.Fill>
      </Rectangle>
      <Grid x:Name="RootGrid">
        <Grid.RowDefinitions>
          <RowDefinition Height="54"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="40"/>
        </Grid.RowDefinitions>
        <Border Grid.Row="0" Background="#D9120722" BorderBrush="#5CE8FF44" BorderThickness="0,0,0,1">
          <Grid Margin="14,0">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel x:Name="TitleBrandPanel" Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center" FlowDirection="LeftToRight">
              <Image x:Name="HeaderLogo" Height="36" MaxWidth="290" Stretch="Uniform" VerticalAlignment="Center"/>
              <Border Width="1" Height="28" Background="#FF2EA666" Margin="12,0,12,0"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="HeaderBrand" Text="cyberpunk-rdna2" FontFamily="Bahnschrift" FontWeight="Bold" FontSize="17" Foreground="#F7F2FF"/>
                <TextBlock x:Name="HeaderHint" Style="{StaticResource SmallText}" Foreground="#FF6B9E"/>
              </StackPanel>
            </StackPanel>
            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
              <Border x:Name="ThemeBadgeBorder" Background="#22123A" BorderBrush="#5CE8FF66" BorderThickness="1" CornerRadius="4" Padding="8,3" Margin="0,0,10,0" VerticalAlignment="Center">
                <TextBlock x:Name="ThemeBadge" FontSize="10.5" Foreground="#5CE8FF"/>
              </Border>
              <Button x:Name="LangEnBtn" Style="{StaticResource MiniButton}" Width="38" Margin="0,0,4,0"/>
              <Button x:Name="LangFaBtn" Style="{StaticResource MiniButton}" Width="38" Margin="0,0,10,0"/>
              <Button x:Name="MinBtn" Style="{StaticResource MiniButton}" Margin="0,0,4,0"/>
              <Button x:Name="CloseBtn" Style="{StaticResource MiniButton}" BorderBrush="#FF6B9E"/>
            </StackPanel>
          </Grid>
        </Border>
        <Grid x:Name="ContentGrid" Grid.Row="1" Margin="12,8,12,6">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="292"/>
            <ColumnDefinition Width="10"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="10"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="GameSectionTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="GameFolderLabel" FontSize="10.5" Foreground="#B9A7CC"/>
                <Border Background="#180B2CD9" BorderBrush="#5CE8FF33" BorderThickness="1" CornerRadius="4" Padding="6,4" Margin="0,3,0,5">
                  <TextBlock x:Name="GamePathText" FontSize="10.5" Foreground="#F7F2FF" TextWrapping="Wrap" MaxHeight="42" TextTrimming="CharacterEllipsis"/>
                </Border>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="6"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Button x:Name="DetectBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="BrowseBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="PresetsSectionTitle" Style="{StaticResource SectionHeader}"/>
                <Button x:Name="PresetSeriesSBtn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetSeriesSDesc" Style="{StaticResource SmallText}" Margin="2,0,0,6"/>
                <Button x:Name="PresetPS5Btn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetPS5Desc" Style="{StaticResource SmallText}" Margin="2,0,0,6"/>
                <Button x:Name="PresetPS5ProBtn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetPS5ProDesc" Style="{StaticResource SmallText}" Margin="2,0,0,8"/>
                <TextBlock x:Name="BackupsLabel" Style="{StaticResource SectionHeader}"/>
                <Grid Margin="0,0,0,5">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions>
                  <Button x:Name="BackupPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BackupNameText" FontSize="10.5" Foreground="#D8C9EA" HorizontalAlignment="Center" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                  </Border>
                  <Button x:Name="BackupNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="6"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Button x:Name="BackupBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="RestoreBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <Button x:Name="ApplyBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,6" Background="#24103A" BorderBrush="#A85CFF"/>
                <Button x:Name="PrepareBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,6"/>
                <Button x:Name="RunBtn" Style="{StaticResource NeonButton}" Height="38" FontSize="14" Background="#2A0B2A" BorderBrush="#5CE8FF" Foreground="#FFFFFF"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
          <Border Grid.Column="2" Style="{StaticResource GlassPanel}">
            <StackPanel>
              <TextBlock x:Name="UpscaleSectionTitle" Style="{StaticResource SectionHeader}"/>
              <StackPanel x:Name="UpscaleRows"/>
            </StackPanel>
          </Border>
          <Border Grid.Column="4" Style="{StaticResource GlassPanel}">
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
              </Grid.RowDefinitions>
              <TextBlock x:Name="QualitySectionTitle" Grid.Row="0" Style="{StaticResource SectionHeader}"/>
              <StackPanel x:Name="QualityRows" Grid.Row="1"/>
              <TextBlock x:Name="LogTitle" Grid.Row="2" Style="{StaticResource SectionHeader}" Margin="0,6,0,4"/>
              <Border Grid.Row="3" Background="#C805030B" BorderBrush="#5CE8FF33" BorderThickness="1" CornerRadius="5" Padding="5">
                <TextBox x:Name="LogBox" IsReadOnly="True" Background="Transparent" Foreground="#B9E9FF" BorderThickness="0"
                         FontFamily="Consolas" FontSize="10.5" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" AcceptsReturn="True"/>
              </Border>
            </Grid>
          </Border>
        </Grid>
        <Border Grid.Row="2" Background="#E00A0618" BorderBrush="#FF2EA644" BorderThickness="0,1,0,0">
          <Grid Margin="14,0">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <Border Grid.Column="0" Width="7" Height="7" CornerRadius="4" Background="#5CE8FF" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <TextBlock x:Name="StatusText" Grid.Column="1" VerticalAlignment="Center" FontSize="11.5" Foreground="#F7F2FF" TextTrimming="CharacterEllipsis"/>
            <TextBlock x:Name="StatusBrand" Grid.Column="2" VerticalAlignment="Center" FontFamily="Bahnschrift" FontSize="10.5" Foreground="#FF6B9E" Text="cyberpunk-rdna2"/>
          </Grid>
        </Border>
      </Grid>
    </Grid>
  </Border>
</Window>
'@

$script:Window = [Windows.Markup.XamlReader]::Parse($xaml)
function N([string]$Name) { return $script:Window.FindName($Name) }

$script:OuterFrame = N 'OuterFrame'
$script:BgCanvas = N 'BgCanvas'
$script:TitleBrandPanel = N 'TitleBrandPanel'
$script:HeaderLogo = N 'HeaderLogo'
$script:HeaderBrand = N 'HeaderBrand'
$script:HeaderHint = N 'HeaderHint'
$script:ThemeBadgeBorder = N 'ThemeBadgeBorder'
$script:ThemeBadge = N 'ThemeBadge'
$script:LangEnBtn = N 'LangEnBtn'
$script:LangFaBtn = N 'LangFaBtn'
$script:MinBtn = N 'MinBtn'
$script:CloseBtn = N 'CloseBtn'
$script:ContentGrid = N 'ContentGrid'
$script:GameSectionTitle = N 'GameSectionTitle'
$script:GameFolderLabel = N 'GameFolderLabel'
$script:GamePathText = N 'GamePathText'
$script:DetectBtn = N 'DetectBtn'
$script:BrowseBtn = N 'BrowseBtn'
$script:PresetsSectionTitle = N 'PresetsSectionTitle'
$script:PresetSeriesSBtn = N 'PresetSeriesSBtn'
$script:PresetSeriesSDesc = N 'PresetSeriesSDesc'
$script:PresetPS5Btn = N 'PresetPS5Btn'
$script:PresetPS5Desc = N 'PresetPS5Desc'
$script:PresetPS5ProBtn = N 'PresetPS5ProBtn'
$script:PresetPS5ProDesc = N 'PresetPS5ProDesc'
$script:BackupsLabel = N 'BackupsLabel'
$script:BackupPrevBtn = N 'BackupPrevBtn'
$script:BackupNameText = N 'BackupNameText'
$script:BackupNextBtn = N 'BackupNextBtn'
$script:BackupBtn = N 'BackupBtn'
$script:RestoreBtn = N 'RestoreBtn'
$script:ApplyBtn = N 'ApplyBtn'
$script:PrepareBtn = N 'PrepareBtn'
$script:RunBtn = N 'RunBtn'
$script:UpscaleSectionTitle = N 'UpscaleSectionTitle'
$script:UpscaleRows = N 'UpscaleRows'
$script:QualitySectionTitle = N 'QualitySectionTitle'
$script:QualityRows = N 'QualityRows'
$script:LogTitle = N 'LogTitle'
$script:LogBox = N 'LogBox'
$script:StatusText = N 'StatusText'
$script:StatusBrand = N 'StatusBrand'

function Add-TextItem($Control, [string]$Key) {
    $script:TextItems.Add(@{ Control = $Control; Key = $Key })
}

Add-TextItem $script:HeaderBrand 'brand_title'
Add-TextItem $script:HeaderHint 'brand_hint'
Add-TextItem $script:ThemeBadge 'f10_theme_badge'
Add-TextItem $script:GameSectionTitle 'game_section'
Add-TextItem $script:GameFolderLabel 'game_folder_label'
Add-TextItem $script:DetectBtn 'detect'
Add-TextItem $script:BrowseBtn 'browse'
Add-TextItem $script:PresetsSectionTitle 'presets_section'
Add-TextItem $script:PresetSeriesSBtn 'preset_series_s'
Add-TextItem $script:PresetSeriesSDesc 'preset_series_s_desc'
Add-TextItem $script:PresetPS5Btn 'preset_ps5'
Add-TextItem $script:PresetPS5Desc 'preset_ps5_desc'
Add-TextItem $script:PresetPS5ProBtn 'preset_ps5_pro'
Add-TextItem $script:PresetPS5ProDesc 'preset_ps5_pro_desc'
Add-TextItem $script:BackupsLabel 'backups_label'
Add-TextItem $script:BackupBtn 'backup'
Add-TextItem $script:RestoreBtn 'restore'
Add-TextItem $script:ApplyBtn 'apply_settings'
Add-TextItem $script:PrepareBtn 'prepare_cache'
Add-TextItem $script:RunBtn 'run_game'
Add-TextItem $script:UpscaleSectionTitle 'upscale_section'
Add-TextItem $script:QualitySectionTitle 'quality_section'
Add-TextItem $script:LogTitle 'status_section'

function Set-Status([string]$Text) {
    $script:StatusText.Text = $Text
}

function Add-Log([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return }
    $lines = $Text -replace "`r", '' -split "`n"
    foreach ($line in $lines) {
        if (-not $line.Trim()) { continue }
        $stamp = Get-Date -Format 'HH:mm:ss'
        $entry = "[$stamp] $line"
        $script:LogText += $entry + "`r`n"
        Append-LauncherLog $line
    }
    if ($script:LogText.Length -gt 24000) { $script:LogText = $script:LogText.Substring($script:LogText.Length - 24000) }
    $script:LogBox.Text = $script:LogText
    $script:LogBox.ScrollToEnd()
}

function Update-LanguageUi {
    foreach ($item in $script:TextItems) {
        $text = T $item.Key
        $ctrl = $item.Control
        if ($ctrl -is [System.Windows.Controls.TextBlock]) { $ctrl.Text = $text }
        else { $ctrl.Content = $text }
    }
    $script:LangEnBtn.Content = T 'language_en'
    $script:LangFaBtn.Content = T 'language_fa'
    $script:MinBtn.Content = T 'minimize'
    $script:CloseBtn.Content = T 'close'
    $script:BackupPrevBtn.Content = '<'
    $script:BackupNextBtn.Content = '>'
    foreach ($key in $script:RowLabels.Keys) {
        $def = $script:DefsByKey[$key]
        $row = $script:RowLabels[$key]
        $row[0].Text = T $def.Label
        $row[0].ToolTip = T $def.Desc
        $row[1].Text = T $def.Desc
        $row[1].ToolTip = T $def.Desc
        Update-RowDisplay $key
    }
    $script:Window.Title = T 'app_title'
    if ($script:Lang -eq 'fa') {
        $script:ContentGrid.FlowDirection = [System.Windows.FlowDirection]::RightToLeft
        $script:ContentGrid.FontFamily = [System.Windows.Media.FontFamily]::new('Tahoma')
        $script:StatusText.FlowDirection = [System.Windows.FlowDirection]::RightToLeft
        $script:StatusText.FontFamily = [System.Windows.Media.FontFamily]::new('Tahoma')
        $script:LogBox.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
    } else {
        $script:ContentGrid.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        $script:ContentGrid.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI')
        $script:StatusText.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        $script:StatusText.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI')
    }
    $script:LangEnBtn.BorderBrush = if ($script:Lang -eq 'en') { New-HexBrush '#5CE8FF' } else { New-HexBrush '#FF2EA6' }
    $script:LangFaBtn.BorderBrush = if ($script:Lang -eq 'fa') { New-HexBrush '#5CE8FF' } else { New-HexBrush '#FF2EA6' }
}

function Update-RowDisplay([string]$Key) {
    if ($script:UiValueBlocks.ContainsKey($Key)) {
        $script:UiValueBlocks[$Key].Text = Format-Choice ([string]$script:UiValues[$Key])
    }
}

function Step-Setting([string]$Tag) {
    $parts = $Tag -split '\|'
    if ($parts.Count -lt 2) { return }
    $key = $parts[0]
    $delta = [int]$parts[1]
    if (-not $script:DefsByKey.ContainsKey($key)) { return }
    $choices = @($script:DefsByKey[$key].Choices)
    $cur = [string]$script:UiValues[$key]
    $idx = [Array]::IndexOf($choices, $cur)
    if ($idx -lt 0) { $idx = 0 }
    $idx = ($idx + $delta + $choices.Count) % $choices.Count
    $script:UiValues[$key] = [string]$choices[$idx]
    Update-RowDisplay $key
    $script:StatusDirty = $true
    Set-Status (T 'status_modified')
}

function New-SettingRow($Def) {
    $border = New-Object System.Windows.Controls.Border
    $border.Background = New-HexBrush '#120A22A8'
    $border.BorderBrush = New-HexBrush '#FFFFFF16'
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.CornerRadius = [System.Windows.CornerRadius]::new(6)
    $border.Padding = [System.Windows.Thickness]::new(8, 4, 6, 4)
    $border.Margin = [System.Windows.Thickness]::new(0, 0, 0, 5)
    $grid = New-Object System.Windows.Controls.Grid
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c1.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $c2 = New-Object System.Windows.Controls.ColumnDefinition
    $c2.Width = [System.Windows.GridLength]::Auto
    $grid.ColumnDefinitions.Add($c1)
    $grid.ColumnDefinitions.Add($c2)
    $left = New-Object System.Windows.Controls.StackPanel
    $left.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $label = New-Object System.Windows.Controls.TextBlock
    $label.FontSize = 12.5
    $label.FontWeight = [System.Windows.FontWeights]::SemiBold
    $label.Foreground = New-HexBrush '#F7F2FF'
    $label.Text = T $Def.Label
    $label.ToolTip = T $Def.Desc
    $desc = New-Object System.Windows.Controls.TextBlock
    $desc.FontSize = 9.5
    $desc.Foreground = New-HexBrush '#B9A7CC'
    $desc.Text = T $Def.Desc
    $desc.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    $desc.MaxWidth = 170
    $desc.ToolTip = T $Def.Desc
    $left.Children.Add($label) | Out-Null
    $left.Children.Add($desc) | Out-Null
    [System.Windows.Controls.Grid]::SetColumn($left, 0)
    $grid.Children.Add($left) | Out-Null
    $right = New-Object System.Windows.Controls.StackPanel
    $right.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $right.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $prev = New-Object System.Windows.Controls.Button
    $prev.Style = $script:Window.FindResource('MiniButton')
    $prev.Content = '<'
    $prev.Tag = ($Def.Key + '|-1')
    $prev.Add_Click({ param($s, $e) Step-Setting ([string]$s.Tag) })
    $val = New-Object System.Windows.Controls.TextBlock
    $val.Width = 158
    $val.TextAlignment = [System.Windows.TextAlignment]::Center
    $val.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $val.FontSize = 11.5
    $val.FontWeight = [System.Windows.FontWeights]::SemiBold
    $val.Foreground = New-HexBrush '#5CE8FF'
    $next = New-Object System.Windows.Controls.Button
    $next.Style = $script:Window.FindResource('MiniButton')
    $next.Content = '>'
    $next.Tag = ($Def.Key + '|1')
    $next.Add_Click({ param($s, $e) Step-Setting ([string]$s.Tag) })
    $right.Children.Add($prev) | Out-Null
    $right.Children.Add($val) | Out-Null
    $right.Children.Add($next) | Out-Null
    [System.Windows.Controls.Grid]::SetColumn($right, 1)
    $grid.Children.Add($right) | Out-Null
    $border.Child = $grid
    $script:UiValueBlocks[$Def.Key] = $val
    $script:RowLabels[$Def.Key] = @($label, $desc)
    return $border
}

$upscaleDefs = @($script:SettingDefs | Where-Object { $_.Section -eq 'upscale' })
$qualityDefs = @($script:SettingDefs | Where-Object { $_.Section -eq 'quality' })
foreach ($def in $upscaleDefs) { $script:UpscaleRows.Children.Add((New-SettingRow $def)) | Out-Null }
foreach ($def in $qualityDefs) { $script:QualityRows.Children.Add((New-SettingRow $def)) | Out-Null }

function Load-UiFromSettings {
    $vals = Read-IniValues $script:SettingsPath
    foreach ($def in $script:SettingDefs) {
        $choice = ''
        if ($vals.ContainsKey($def.Key)) { $choice = [string]$vals[$def.Key] }
        if ($def.Choices -notcontains $choice) {
            if ($def.Choices -contains 'default') { $choice = 'default' } else { $choice = [string]$def.Choices[0] }
        }
        $script:UiValues[$def.Key] = $choice
        Update-RowDisplay $def.Key
    }
    $script:StatusDirty = $false
}

function Refresh-GamePath {
    if ($script:GameDir -and (Test-GameFolder $script:GameDir)) {
        $script:GamePathText.Text = $script:GameDir
    } else {
        $script:GamePathText.Text = T 'game_folder_none'
    }
    $script:GamePathText.ToolTip = $script:GamePathText.Text
}

function Refresh-Backups {
    $script:Backups = @()
    if (Test-Path -LiteralPath $script:BackupDir -PathType Container) {
        $script:Backups = @(Get-ChildItem -LiteralPath $script:BackupDir -Filter 'settings-*.ini' -File |
            Sort-Object LastWriteTime -Descending)
    }
    if ($script:Backups.Count -eq 0) {
        $script:BackupIndex = 0
        $script:BackupNameText.Text = T 'no_backups'
        $script:RestoreBtn.IsEnabled = $false
    } else {
        if ($script:BackupIndex -ge $script:Backups.Count) { $script:BackupIndex = 0 }
        if ($script:BackupIndex -lt 0) { $script:BackupIndex = $script:Backups.Count - 1 }
        $script:BackupNameText.Text = $script:Backups[$script:BackupIndex].Name
        $script:RestoreBtn.IsEnabled = $true
    }
}

function Save-GameDir([string]$Path) {
    $clean = $Path.Trim().Trim('"')
    if (-not (Test-GameFolder $clean)) {
        Set-Status (T 'status_invalid_game')
        Add-Log ((T 'status_invalid_game') + ' ' + $clean)
        return $false
    }
    $script:GameDir = $clean
    $script:Config.gameDir = $clean
    try { Write-LauncherConfig $script:Config } catch { }
    Refresh-GamePath
    Set-Status ((T 'status_game_set') -f $clean)
    Add-Log ((T 'log_game_folder') -f $clean)
    return $true
}

function Write-CurrentSettings([hashtable]$Updates) {
    $backup = Update-SettingsFile $script:SettingsPath $Updates $script:BackupDir
    Refresh-Backups
    if ($backup) {
        Set-Status ((T 'status_settings_saved') -f $script:SettingsPath, $backup)
    } else {
        Set-Status ((T 'status_settings_saved_no_backup') -f $script:SettingsPath)
    }
}

function Apply-Preset([string]$Name) {
    if (-not $script:Presets.Contains($Name)) { return }
    $preset = $script:Presets[$Name]
    $updates = @{}
    foreach ($key in $preset.Values.Keys) {
        $updates[$key] = [string]$preset.Values[$key]
        $script:UiValues[$key] = [string]$preset.Values[$key]
        Update-RowDisplay $key
    }
    Add-Log ((T 'log_preset') -f $Name, (T $preset.LabelKey))
    Write-CurrentSettings $updates
    $script:StatusDirty = $false
    Set-Status ((T 'status_preset_applied') -f (T $preset.LabelKey))
}

function Update-BackgroundAnimation {
    $script:AnimTick++
    $phase = $script:AnimTick * 0.045
    if ($script:SunGlow) {
        $script:SunGlow.Opacity = 0.42 + 0.18 * [Math]::Sin($phase)
    }
    foreach ($scan in $script:ScanLines) {
        $y = [double]$scan.Tag + $script:AnimTick * 1.8
        if ($y -gt 720) { $y = -10 }
        $scan.Tag = $y
        [System.Windows.Controls.Canvas]::SetTop($scan, $y)
    }
    foreach ($p in $script:Particles) {
        $p.X += $p.VX
        $p.Y += $p.VY
        if ($p.Y -gt 730) { $p.Y = -8; $p.X = Get-Random -Minimum 0 -Maximum 1180 }
        if ($p.X -lt -8) { $p.X = 1188 } elseif ($p.X -gt 1188) { $p.X = -8 }
        [System.Windows.Controls.Canvas]::SetLeft($p.Shape, $p.X)
        [System.Windows.Controls.Canvas]::SetTop($p.Shape, $p.Y)
        $p.Shape.Opacity = 0.22 + 0.38 * [Math]::Abs([Math]::Sin($phase + $p.Phase))
    }
    if ($script:NeonLine) {
        $script:NeonLine.Opacity = 0.35 + 0.25 * [Math]::Sin($phase * 0.7)
    }
}

function Initialize-Background {
    $script:AnimTick = 0
    $script:ScanLines = New-Object System.Collections.Generic.List[object]
    $script:Particles = New-Object System.Collections.Generic.List[object]
    $bgImage = Join-Path $script:AssetDir 'background.jpg'
    if (Test-Path -LiteralPath $bgImage -PathType Leaf) {
        try {
            $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit()
            $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bmp.UriSource = [System.Uri]::new($bgImage)
            $bmp.EndInit()
            $bmp.Freeze()
            $brush = [System.Windows.Media.ImageBrush]::new($bmp)
            $brush.Stretch = [System.Windows.Media.Stretch]::UniformToFill
            $script:BgCanvas.Background = $brush
        } catch { }
    }
    $glow = New-Object System.Windows.Shapes.Ellipse
    $glow.Width = 420
    $glow.Height = 420
    $rg = New-Object System.Windows.Media.RadialGradientBrush
    $rg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(120, 255, 46, 166), 0.0))
    $rg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(0, 168, 92, 255), 1.0))
    $glow.Fill = $rg
    [System.Windows.Controls.Canvas]::SetLeft($glow, 380)
    [System.Windows.Controls.Canvas]::SetTop($glow, -120)
    $script:BgCanvas.Children.Add($glow) | Out-Null
    $script:SunGlow = $glow
    $rng = [System.Random]::new(2077)
    for ($i = 0; $i -lt 28; $i++) {
        $bw = $rng.Next(24, 78)
        $bh = $rng.Next(80, 320)
        $rect = New-Object System.Windows.Shapes.Rectangle
        $rect.Width = $bw
        $rect.Height = $bh
        $rect.Fill = New-HexBrush '#CC07040F'
        [System.Windows.Controls.Canvas]::SetLeft($rect, $i * 44 - 12)
        [System.Windows.Controls.Canvas]::SetTop($rect, 720 - $bh - 36)
        $script:BgCanvas.Children.Add($rect) | Out-Null
    }
    for ($i = 0; $i -lt 42; $i++) {
        $dot = New-Object System.Windows.Shapes.Rectangle
        $dot.Width = $rng.Next(2, 5)
        $dot.Height = $rng.Next(3, 8)
        $col = @('#E6FF2EA6', '#E65CE8FF', '#E6FFE066', '#E6A85CFF')[$rng.Next(0, 4)]
        $dot.Fill = New-HexBrush $col
        $dot.Opacity = 0.45
        [System.Windows.Controls.Canvas]::SetLeft($dot, $rng.Next(20, 1140))
        [System.Windows.Controls.Canvas]::SetTop($dot, $rng.Next(200, 620))
        $script:BgCanvas.Children.Add($dot) | Out-Null
    }
    for ($i = 0; $i -lt 2; $i++) {
        $scan = New-Object System.Windows.Shapes.Rectangle
        $scan.Width = 1180
        $scan.Height = 1.5
        $scan.Fill = New-HexBrush '#665CE8FF'
        $scan.Tag = -20 - ($i * 360)
        [System.Windows.Controls.Canvas]::SetTop($scan, [double]$scan.Tag)
        $script:BgCanvas.Children.Add($scan) | Out-Null
        $script:ScanLines.Add($scan)
    }
    $line = New-Object System.Windows.Shapes.Rectangle
    $line.Width = 1180
    $line.Height = 2
    $line.Fill = New-HexBrush '#AAFF2EA6'
    [System.Windows.Controls.Canvas]::SetTop($line, 652)
    $script:BgCanvas.Children.Add($line) | Out-Null
    $script:NeonLine = $line
    for ($i = 0; $i -lt 26; $i++) {
        $dot = New-Object System.Windows.Shapes.Ellipse
        $dot.Width = $rng.Next(2, 5)
        $dot.Height = $dot.Width
        $color = if ($i % 2 -eq 0) { '#CC5CE8FF' } else { '#CCFF2EA6' }
        $dot.Fill = New-HexBrush $color
        [System.Windows.Controls.Canvas]::SetLeft($dot, $rng.Next(0, 1180))
        [System.Windows.Controls.Canvas]::SetTop($dot, $rng.Next(0, 720))
        $script:BgCanvas.Children.Add($dot) | Out-Null
        $script:Particles.Add(@{ Shape = $dot; X = [double]$rng.Next(0, 1180); Y = [double]$rng.Next(0, 720); VX = ($rng.NextDouble() * 0.8 - 0.4); VY = (0.5 + $rng.NextDouble() * 1.4); Phase = $rng.NextDouble() * 6.28 })
    }
    $script:AnimTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:AnimTimer.Interval = [TimeSpan]::FromMilliseconds(33)
    $script:AnimTimer.Add_Tick({ Update-BackgroundAnimation })
    $script:AnimTimer.Start()
}

function Set-Busy([bool]$Busy) {
    foreach ($ctrl in @($script:ApplyBtn, $script:PrepareBtn, $script:RunBtn, $script:BackupBtn, $script:RestoreBtn, $script:DetectBtn, $script:BrowseBtn,
        $script:PresetSeriesSBtn, $script:PresetPS5Btn, $script:PresetPS5ProBtn, $script:BackupPrevBtn, $script:BackupNextBtn)) {
        $ctrl.IsEnabled = -not $Busy
    }
    if (-not $Busy) { $script:RestoreBtn.IsEnabled = ($script:Backups.Count -gt 0) }
}

function Read-NewProcessText([string]$Path, [string]$Which) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    $offset = 0
    if ($Which -eq 'out') { $offset = $script:OutOffset } else { $offset = $script:ErrOffset }
    try {
        $fs = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            if ($fs.Length -le $offset) { return '' }
            $fs.Position = $offset
            $count = [int]($fs.Length - $offset)
            $buf = New-Object byte[] $count
            $read = $fs.Read($buf, 0, $count)
            if ($Which -eq 'out') { $script:OutOffset = $offset + $read } else { $script:ErrOffset = $offset + $read }
            return [Text.Encoding]::UTF8.GetString($buf, 0, $read)
        } finally { $fs.Dispose() }
    } catch { return '' }
}

function Start-ToolProcess([string]$Mode) {
    if ($script:ActiveProcess) {
        Set-Status (T 'status_wait')
        return
    }
    if (-not (Test-GameFolder $script:GameDir)) {
        Set-Status (T 'status_no_game')
        Add-Log (T 'status_no_game')
        return
    }
    if ($Mode -eq 'run') {
        $running = Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue
        if ($running) {
            Set-Status (T 'status_game_running')
            Add-Log (T 'status_game_running')
            return
        }
    }
    $tool = if ($Mode -eq 'prepare') { 'PREPARE_AMD.ps1' } else { 'PLAY_AMD.ps1' }
    $scriptPath = Join-Path $script:BuildRoot ('scripts\' + $tool)
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        $msg = ((T 'status_error') -f ("Missing script: " + $scriptPath))
        Set-Status $msg
        Add-Log $msg
        return
    }
    Add-Log $(if ($Mode -eq 'prepare') { T 'log_prepare' } else { T 'log_run' })
    Set-Status $(if ($Mode -eq 'prepare') { T 'status_prepare_started' } else { T 'status_run_started' })
    $pwsh = Ensure-PwshPath $script:BuildRoot
    if (-not $pwsh) {
        Set-Status (T 'status_pwsh_missing')
        Add-Log (T 'status_pwsh_missing')
        return
    }
    $logDir = Join-Path $script:StateDir 'logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $out = Join-Path $logDir ($Mode + '-' + $stamp + '.out.log')
    $err = Join-Path $logDir ($Mode + '-' + $stamp + '.err.log')
    $arg = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $scriptPath + '" -GameDirectory "' + $script:GameDir + '"'
    try {
        $proc = Start-Process -FilePath $pwsh -ArgumentList $arg -WorkingDirectory $script:BuildRoot -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
    } catch {
        $msg = ((T 'status_prepare_failed') + ' ' + $_.Exception.Message)
        Set-Status $msg
        Add-Log $msg
        return
    }
    $script:ActiveProcess = $proc
    $script:ActiveMode = $Mode
    $script:OutOffset = 0
    $script:ErrOffset = 0
    $script:ActiveOut = $out
    $script:ActiveErr = $err
    Set-Busy $true
    $script:ProcTimer.Start()
    if ($Mode -eq 'run') {
        $script:Window.WindowState = [System.Windows.WindowState]::Minimized
    }
}

function Update-ProcessWatch {
    if (-not $script:ActiveProcess) { $script:ProcTimer.Stop(); return }
    $txt = Read-NewProcessText $script:ActiveOut 'out'
    if ($txt) { Add-Log $txt }
    $errTxt = Read-NewProcessText $script:ActiveErr 'err'
    if ($errTxt) { Add-Log $errTxt }
    if ($script:ActiveProcess.HasExited) {
        $code = $script:ActiveProcess.ExitCode
        $txt = Read-NewProcessText $script:ActiveOut 'out'
        if ($txt) { Add-Log $txt }
        $errTxt = Read-NewProcessText $script:ActiveErr 'err'
        if ($errTxt) { Add-Log $errTxt }
        $mode = $script:ActiveMode
        $script:ActiveProcess = $null
        $script:ActiveMode = ''
        $script:ProcTimer.Stop()
        Add-Log ((T 'log_process_exit') -f $code)
        if ($code -eq 0) {
            if ($mode -eq 'prepare') { Set-Status ((T 'status_prepare_done') -f $code) }
            else { Set-Status ((T 'status_run_done') -f $code) }
        } else {
            Set-Status ((T 'status_prepare_done') -f $code)
        }
        Set-Busy $false
        if ($mode -eq 'run' -and $script:Window.WindowState -eq [System.Windows.WindowState]::Minimized) {
            $script:Window.WindowState = [System.Windows.WindowState]::Normal
            $script:Window.Activate()
        }
    }
}

function Update-Language([string]$Code) {
    Load-Language $Code
    $script:Config.language = $Code
    try { Write-LauncherConfig $script:Config } catch { }
    Update-LanguageUi
    Refresh-GamePath
    Refresh-Backups
    Set-Status (T 'status_ready')
}

function Initialize-Ui {
    $iconPath = Join-Path $script:AssetDir 'icon.png'
    if (-not (Test-Path -LiteralPath $iconPath -PathType Leaf)) { $iconPath = Join-Path $script:AssetDir 'icon.ico' }
    if (Test-Path -LiteralPath $iconPath -PathType Leaf) {
        try {
            $icon = New-Object System.Windows.Media.Imaging.BitmapImage
            $icon.BeginInit()
            $icon.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $icon.UriSource = [System.Uri]::new($iconPath)
            $icon.EndInit()
            $script:Window.Icon = $icon
        } catch { }
    }
    $logoPath = Join-Path $script:AssetDir 'logo.png'
    if (Test-Path -LiteralPath $logoPath -PathType Leaf) {
        try {
            $logo = New-Object System.Windows.Media.Imaging.BitmapImage
            $logo.BeginInit()
            $logo.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $logo.UriSource = [System.Uri]::new($logoPath)
            $logo.EndInit()
            $script:HeaderLogo.Source = $logo
        } catch { }
    }
    Initialize-Background
    $script:ProcTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:ProcTimer.Interval = [TimeSpan]::FromMilliseconds(450)
    $script:ProcTimer.Add_Tick({ Update-ProcessWatch })

    $script:TitleBrandPanel.Add_MouseLeftButtonDown({ param($s, $e) if ($e.ButtonState -eq [System.Windows.Input.MouseButtonState]::Pressed) { try { $script:Window.DragMove() } catch { } } })
    $script:MinBtn.Add_Click({ $script:Window.WindowState = [System.Windows.WindowState]::Minimized })
    $script:CloseBtn.Add_Click({ $script:Window.Close() })
    $script:LangEnBtn.Add_Click({ Update-Language 'en' })
    $script:LangFaBtn.Add_Click({ Update-Language 'fa' })
    $script:DetectBtn.Add_Click({
        $found = Find-GameFolder $script:BuildRoot ''
        if ($found) { [void](Save-GameDir $found) }
        else { Set-Status (T 'status_no_game'); Add-Log (T 'status_no_game') }
    })
    $script:BrowseBtn.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = T 'dialog_choose_folder'
        if ($script:GameDir -and (Test-Path -LiteralPath $script:GameDir -PathType Container)) { $dlg.SelectedPath = $script:GameDir }
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { [void](Save-GameDir $dlg.SelectedPath) }
    })
    $script:PresetSeriesSBtn.Add_Click({ Apply-Preset 'series-s' })
    $script:PresetPS5Btn.Add_Click({ Apply-Preset 'ps5' })
    $script:PresetPS5ProBtn.Add_Click({ Apply-Preset 'ps5-pro' })
    $script:ApplyBtn.Add_Click({
        $updates = @{}
        foreach ($def in $script:SettingDefs) { $updates[$def.Key] = [string]$script:UiValues[$def.Key] }
        Add-Log ((T 'log_apply') -f $updates.Count)
        Write-CurrentSettings $updates
        $script:StatusDirty = $false
    })
    $script:BackupBtn.Add_Click({
        if (-not (Test-Path -LiteralPath $script:SettingsPath -PathType Leaf)) {
            Set-Status (T 'status_settings_missing')
            Add-Log (T 'status_settings_missing')
            return
        }
        $backup = Backup-SettingsFile $script:SettingsPath $script:BackupDir
        Refresh-Backups
        $script:BackupIndex = 0
        Refresh-Backups
        if ($backup) {
            Set-Status ((T 'status_backup_done') -f $backup)
            Add-Log ((T 'log_backup') -f $backup)
        }
    })
    $script:RestoreBtn.Add_Click({
        if ($script:Backups.Count -eq 0) { Set-Status (T 'status_no_backups'); return }
        $chosen = $script:Backups[$script:BackupIndex].FullName
        try {
            $safety = Restore-SettingsFile $script:SettingsPath $chosen $script:BackupDir
            Add-Log ((T 'log_restore') -f $chosen)
            Load-UiFromSettings
            $script:BackupIndex = 0
            Refresh-Backups
            Set-Status ((T 'status_restore_done') -f (Split-Path -Leaf $chosen))
        } catch {
            Set-Status ((T 'status_error') -f $_.Exception.Message)
        }
    })
    $script:BackupPrevBtn.Add_Click({
        if ($script:Backups.Count -gt 0) {
            $script:BackupIndex = ($script:BackupIndex - 1 + $script:Backups.Count) % $script:Backups.Count
            Refresh-Backups
        }
    })
    $script:BackupNextBtn.Add_Click({
        if ($script:Backups.Count -gt 0) {
            $script:BackupIndex = ($script:BackupIndex + 1) % $script:Backups.Count
            Refresh-Backups
        }
    })
    $script:PrepareBtn.Add_Click({ Start-ToolProcess 'prepare' })
    $script:RunBtn.Add_Click({ Start-ToolProcess 'run' })
    $script:Window.Add_Closing({
        try { if ($script:AnimTimer) { $script:AnimTimer.Stop() } } catch { }
        try { if ($script:ProcTimer) { $script:ProcTimer.Stop() } } catch { }
    })
    $script:Window.Add_Loaded({
        Load-UiFromSettings
        Update-LanguageUi
        Refresh-GamePath
        Refresh-Backups
        $themeState = 'missing'
        try { $themeState = Initialize-CyberTheme $script:BuildRoot } catch { }
        Add-Log (T 'log_launcher_started')
        Add-Log ((T 'log_settings_path') -f $script:SettingsPath)
        if ($script:GameDir) { Add-Log ((T 'log_game_folder') -f $script:GameDir) }
        if ($themeState -eq 'applied') { Add-Log (T 'status_theme_applied') }
        elseif ($themeState -eq 'kept') { Add-Log (T 'status_theme_exists') }
        Set-Status (T 'status_ready')
        $script:Window.Activate() | Out-Null
    })
}

try {
    Initialize-Ui
    $script:Window.ShowDialog() | Out-Null
} catch {
    $msg = $_.Exception.Message
    try { Append-LauncherLog ('FATAL: ' + $msg) } catch { }
    try { [System.Windows.MessageBox]::Show('cyberpunk-rdna2 Launcher error: ' + $msg, 'cyberpunk-rdna2 Launcher', 'OK', 'Error') | Out-Null } catch { }
    Write-Error $msg
    exit 1
}
