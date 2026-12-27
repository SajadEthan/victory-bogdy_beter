param(
    [switch]$SelfTest,
    [string]$Root = '',
    [switch]$Maintenance
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:Brand = 'cyberpunk-rdna2'
$script:VersionLabel = 'Core 12'
$script:BenchScenes = @('city', 'driving', 'interior')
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
    if (-not [string]::IsNullOrWhiteSpace($Given)) {
        $g = $Given.Trim().Trim('"')
        try {
            if (Test-Path -LiteralPath $g -PathType Container) { return (Resolve-Path -LiteralPath $g).Path }
        } catch { }
    }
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

function Normalize-AutoBackupDays([object]$Value) {
    $n = 0
    if ($null -ne $Value) {
        if ([int]::TryParse([string]$Value, [ref]$n)) {
            if ($n -eq 1 -or $n -eq 3 -or $n -eq 7) { return $n }
        }
    }
    return 3
}

function Read-LauncherConfig {
    $cfg = @{ language = ''; gameDir = ''; autoBackupDays = 3 }
    if (Test-Path -LiteralPath $script:ConfigPath -PathType Leaf) {
        try {
            $raw = [IO.File]::ReadAllText($script:ConfigPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($raw.PSObject.Properties.Name -contains 'language') { $cfg.language = [string]$raw.language }
            if ($raw.PSObject.Properties.Name -contains 'gameDir') { $cfg.gameDir = [string]$raw.gameDir }
            if ($raw.PSObject.Properties.Name -contains 'autoBackupDays') { $cfg.autoBackupDays = Normalize-AutoBackupDays $raw.autoBackupDays }
        } catch { }
    }
    return $cfg
}

function Write-LauncherConfig([hashtable]$Cfg) {
    New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null
    $days = 3
    if ($Cfg.ContainsKey('autoBackupDays')) { $days = Normalize-AutoBackupDays $Cfg.autoBackupDays }
    $json = [ordered]@{ language = [string]$Cfg.language; gameDir = [string]$Cfg.gameDir; autoBackupDays = [int]$days } | ConvertTo-Json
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

$script:ChoiceQuality = @('default', 'low', 'medium', 'high', 'ultra')
$script:ChoiceSwitch = @('default', 'off', 'on')
$script:ChoiceSize = @('default', '5120x1440', '3840x2400', '3840x2160', '3840x1600', '3440x1440', '2560x1600', '2560x1440', '2560x1080', '1920x1200', '1920x1080', '1680x1050', '1664x936', '1280x800', '1280x720')
$script:ChoiceExposure = @('default', '-2.0', '-1.5', '-1.0', '-0.75', '-0.5', '-0.25', '0.0', '+0.25', '+0.5', '+0.75', '+1.0', '+1.5', '+2.0')
$script:ChoiceDensity = @('default', '0%', '10%', '25%', '40%', '50%', '65%', '75%', '85%', '100%', '125%', '150%')
$script:ChoiceDrawScale = @('default', '20%', '30%', '40%', '50%', '60%', '70%', '80%', '90%', '100%', '125%', '150%')
$script:ChoiceLodScale = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2', '4')
$script:ChoiceFov = @('default') + @(70..120 | ForEach-Object { [string]$_ })
$script:ChoiceGamma = @('default') + @(0..30 | ForEach-Object { [string]$_ })
$script:ChoicePad = @('default', 'A', 'B', 'X', 'Y', 'LB', 'RB', 'LS', 'RS', 'View', 'Menu', 'Up', 'Down', 'Left', 'Right')
$script:SettingDefs = @(
    @{ Key = 'upscaler'; Section = 'upscale'; Label = 'upscaler'; Desc = 'desc_upscaler'; Choices = @('default', 'fsr', 'xess') },
    @{ Key = 'fsr_version'; Section = 'upscale'; Label = 'fsr_version'; Desc = 'desc_fsr_version'; Choices = @('default', '4', '3.1') },
    @{ Key = 'upscaler_mode'; Section = 'upscale'; Label = 'upscaler_mode'; Desc = 'desc_upscaler_mode'; Choices = @('default', 'native', 'ultra quality', 'high quality', 'quality', 'balanced', 'performance', 'ultra performance') },
    @{ Key = 'upscaler_sharpening'; Section = 'upscale'; Label = 'upscaler_sharpening'; Desc = 'desc_upscaler_sharpening'; Choices = @('default', 'off', '0.1', '0.2', '0.3', '0.4', '0.5', '0.6', '0.7', '0.8', '0.9', '1') },
    @{ Key = 'frame_generation'; Section = 'upscale'; Label = 'frame_generation'; Desc = 'desc_frame_generation'; Choices = @('default', 'off', '2x', '3x', '4x', '6x') },
    @{ Key = 'frame_generator'; Section = 'upscale'; Label = 'frame_generator'; Desc = 'desc_frame_generator'; Choices = @('default', 'fsr', 'xess', 'bogdy', 'dlss') },
    @{ Key = 'fsr_hudless'; Section = 'upscale'; Label = 'fsr_hudless'; Desc = 'desc_fsr_hudless'; Choices = @('default', 'on', 'off') },
    @{ Key = 'fsr_fg_generated'; Section = 'upscale'; Label = 'fsr_fg_generated'; Desc = 'desc_fsr_fg_generated'; Choices = @('default', '1', '2', '3') },
    @{ Key = 'fg_own_multi'; Section = 'upscale'; Label = 'fg_own_multi'; Desc = 'desc_fg_own_multi'; Choices = @('default', 'off', 'on') },
    @{ Key = 'antilag2'; Section = 'upscale'; Label = 'antilag2'; Desc = 'desc_antilag2'; Choices = @('default', 'off', 'on') },
    @{ Key = 'ray_tracing'; Section = 'quality'; Label = 'ray_tracing'; Desc = 'desc_ray_tracing'; Choices = @('default', 'off', 'lite', 'full', 'series-s', 'ps5', 'ps5-pro') },
    @{ Key = 'rdna2_quality'; Section = 'quality'; Label = 'rdna2_quality'; Desc = 'desc_rdna2_quality'; Choices = @('default', 'auto', 'on', 'off') },
    @{ Key = 'image_preset'; Section = 'quality'; Label = 'image_preset'; Desc = 'desc_image_preset'; Choices = @('default', 'off', 'clarity', 'clarity-trees', 'highest') },
    @{ Key = 'texture_detail'; Section = 'quality'; Label = 'texture_detail'; Desc = 'desc_texture_detail'; Choices = @('default', 'full', '1 level down', '2 levels down') },
    @{ Key = 'texture_preset'; Section = 'quality'; Label = 'texture_preset'; Desc = 'desc_texture_preset'; Choices = @('default', 'max', 'balanced', '8gb') },
    @{ Key = 'motion_blur'; Section = 'quality'; Label = 'motion_blur'; Desc = 'desc_motion_blur'; Choices = @('default', 'off', 'on') },
    @{ Key = 'anisotropy'; Section = 'quality'; Label = 'anisotropy'; Desc = 'desc_anisotropy'; Choices = @('default', '2x', '4x', '8x', '16x') },
    @{ Key = 'resolution'; Section = 'quality'; Label = 'resolution'; Desc = 'desc_resolution'; Choices = $script:ChoiceSize },
    @{ Key = 'display_mode'; Section = 'quality'; Label = 'display_mode'; Desc = 'desc_display_mode'; Choices = @('default', 'borderless', 'windowed') },
    @{ Key = 'hdr'; Section = 'quality'; Label = 'hdr'; Desc = 'desc_hdr'; Choices = @('default', 'auto', 'off', 'on') },
    @{ Key = 'vsync'; Section = 'quality'; Label = 'vsync'; Desc = 'desc_vsync'; Choices = @('default', 'off', 'on') },
    @{ Key = 'frame_rate'; Section = 'quality'; Label = 'frame_rate'; Desc = 'desc_frame_rate'; Choices = @('default', '20', '30', '40', '60', '120', 'unlimited') },
    @{ Key = 'fps_mode'; Section = 'quality'; Label = 'fps_mode'; Desc = 'desc_fps_mode'; Choices = @('default', 'off', 'on', 'max') },
    @{ Key = 'exposure'; Section = 'quality'; Label = 'exposure'; Desc = 'desc_exposure'; Choices = $script:ChoiceExposure },
    @{ Key = 'color_grade'; Section = 'quality'; Label = 'color_grade'; Desc = 'desc_color_grade'; Choices = @('default', 'off', 'vivid', 'neon', 'cinematic', 'cool', 'warm') },
    @{ Key = 'vram_target'; Section = 'quality'; Label = 'vram_target'; Desc = 'desc_vram_target'; Choices = @('default', '60%', '70%', '75%', '80%', '85%', '88%', '90%', '95%') },
    @{ Key = 'mip_bias'; Section = 'quality'; Label = 'mip_bias'; Desc = 'desc_mip_bias'; Choices = @('default', 'off', 'auto-soft', 'auto') },
    @{ Key = 'mip_bias_static'; Section = 'quality'; Label = 'mip_bias_static'; Desc = 'desc_mip_bias_static'; Choices = @('default', 'off', '-0.25', '-0.5', '-0.75', '-1') },
    @{ Key = 'first_person'; Section = 'quality'; Label = 'first_person'; Desc = 'desc_first_person'; Choices = @('default', 'off', 'on') },
    @{ Key = 'directional_shadow_quality'; Section = 'quality'; Label = 'directional_shadow_quality'; Desc = 'desc_directional_shadow_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'local_shadow_quality'; Section = 'quality'; Label = 'local_shadow_quality'; Desc = 'desc_local_shadow_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'shadow_soft_shadows'; Section = 'quality'; Label = 'shadow_soft_shadows'; Desc = 'desc_shadow_soft_shadows'; Choices = $script:ChoiceQuality },
    @{ Key = 'shadow_alpha_shadow_quality'; Section = 'quality'; Label = 'shadow_alpha_shadow_quality'; Desc = 'desc_shadow_alpha_shadow_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'shadow_grass_shadows'; Section = 'quality'; Label = 'shadow_grass_shadows'; Desc = 'desc_shadow_grass_shadows'; Choices = $script:ChoiceQuality },
    @{ Key = 'shadow_alpha_tinted_shadows'; Section = 'quality'; Label = 'shadow_alpha_tinted_shadows'; Desc = 'desc_shadow_alpha_tinted_shadows'; Choices = $script:ChoiceSwitch },
    @{ Key = 'shadow_long_shadows'; Section = 'quality'; Label = 'shadow_long_shadows'; Desc = 'desc_shadow_long_shadows'; Choices = $script:ChoiceSwitch },
    @{ Key = 'shadow_particle_shadows'; Section = 'quality'; Label = 'shadow_particle_shadows'; Desc = 'desc_shadow_particle_shadows'; Choices = $script:ChoiceSwitch },
    @{ Key = 'directional_screen_space_shadow_quality'; Section = 'quality'; Label = 'directional_screen_space_shadow_quality'; Desc = 'desc_directional_screen_space_shadow_quality'; Choices = @('default', '0', '1', '2', '3') },
    @{ Key = 'world_height_shadow_quality'; Section = 'quality'; Label = 'world_height_shadow_quality'; Desc = 'desc_world_height_shadow_quality'; Choices = @('default', '0', '1', '2', '3') },
    @{ Key = 'alpha_transmission'; Section = 'quality'; Label = 'alpha_transmission'; Desc = 'desc_alpha_transmission'; Choices = $script:ChoiceQuality },
    @{ Key = 'ped_max_texture_quality'; Section = 'quality'; Label = 'ped_max_texture_quality'; Desc = 'desc_ped_max_texture_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'ped_prop_max_texture_quality'; Section = 'quality'; Label = 'ped_prop_max_texture_quality'; Desc = 'desc_ped_prop_max_texture_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'subsurface_scatter_quality'; Section = 'quality'; Label = 'subsurface_scatter_quality'; Desc = 'desc_subsurface_scatter_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'decal_quality'; Section = 'quality'; Label = 'decal_quality'; Desc = 'desc_decal_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_quality'; Section = 'quality'; Label = 'water_quality'; Desc = 'desc_water_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_lighting_quality'; Section = 'quality'; Label = 'water_lighting_quality'; Desc = 'desc_water_lighting_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_simulation_quality'; Section = 'quality'; Label = 'water_simulation_quality'; Desc = 'desc_water_simulation_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_surface_wave_sim_quality'; Section = 'quality'; Label = 'water_surface_wave_sim_quality'; Desc = 'desc_water_surface_wave_sim_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_tessellation_quality'; Section = 'quality'; Label = 'water_tessellation_quality'; Desc = 'desc_water_tessellation_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'water_reflection_ssr'; Section = 'quality'; Label = 'water_reflection_ssr'; Desc = 'desc_water_reflection_ssr'; Choices = $script:ChoiceSwitch },
    @{ Key = 'water_reflection_res_x'; Section = 'quality'; Label = 'water_reflection_res_x'; Desc = 'desc_water_reflection_res_x'; Choices = @('default', '256', '512', '1024', '2048') },
    @{ Key = 'water_reflection_res_y'; Section = 'quality'; Label = 'water_reflection_res_y'; Desc = 'desc_water_reflection_res_y'; Choices = @('default', '128', '256', '512', '1024') },
    @{ Key = 'tex_lod_scale_buildings'; Section = 'quality'; Label = 'tex_lod_scale_buildings'; Desc = 'desc_tex_lod_scale_buildings'; Choices = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2', '4') },
    @{ Key = 'tex_lod_scale_lod'; Section = 'quality'; Label = 'tex_lod_scale_lod'; Desc = 'desc_tex_lod_scale_lod'; Choices = @('default', '0.5', '1', '1.5', '2', '3', '4', '8') },
    @{ Key = 'texture_streaming_quality'; Section = 'quality'; Label = 'texture_streaming_quality'; Desc = 'desc_texture_streaming_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'max_tex_upgrades_per_frame'; Section = 'quality'; Label = 'max_tex_upgrades_per_frame'; Desc = 'desc_max_tex_upgrades_per_frame'; Choices = @('default', '1', '2', '5', '10', '20', '40') },
    @{ Key = 'imposter_quality'; Section = 'quality'; Label = 'imposter_quality'; Desc = 'desc_imposter_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'tree_quality'; Section = 'quality'; Label = 'tree_quality'; Desc = 'desc_tree_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'pom_quality'; Section = 'quality'; Label = 'pom_quality'; Desc = 'desc_pom_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'lighting_quality'; Section = 'quality'; Label = 'lighting_quality'; Desc = 'desc_lighting_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'global_illumination_quality'; Section = 'quality'; Label = 'global_illumination_quality'; Desc = 'desc_global_illumination_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'reflection_quality'; Section = 'quality'; Label = 'reflection_quality'; Desc = 'desc_reflection_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'particle_quality'; Section = 'quality'; Label = 'particle_quality'; Desc = 'desc_particle_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'tessellation'; Section = 'quality'; Label = 'tessellation'; Desc = 'desc_tessellation'; Choices = $script:ChoiceQuality },
    @{ Key = 'fur_display_quality'; Section = 'quality'; Label = 'fur_display_quality'; Desc = 'desc_fur_display_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'deepsurface_quality'; Section = 'quality'; Label = 'deepsurface_quality'; Desc = 'desc_deepsurface_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'hair_simulation_quality'; Section = 'quality'; Label = 'hair_simulation_quality'; Desc = 'desc_hair_simulation_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'weapon_max_texture_quality'; Section = 'quality'; Label = 'weapon_max_texture_quality'; Desc = 'desc_weapon_max_texture_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'vehicle_max_texture_quality'; Section = 'quality'; Label = 'vehicle_max_texture_quality'; Desc = 'desc_vehicle_max_texture_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'vehicle_hd_count'; Section = 'quality'; Label = 'vehicle_hd_count'; Desc = 'desc_vehicle_hd_count'; Choices = @('default', '0', '1', '2', '3', '4', '6', '8') },
    @{ Key = 'vehicle_lod_bias'; Section = 'quality'; Label = 'vehicle_lod_bias'; Desc = 'desc_vehicle_lod_bias'; Choices = @('default', '-1', '-0.5', '0', '0.5', '1') },
    @{ Key = 'tex_lod_scale_global'; Section = 'quality'; Label = 'tex_lod_scale_global'; Desc = 'desc_tex_lod_scale_global'; Choices = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2', '4') },
    @{ Key = 'tex_lod_scale_hd'; Section = 'quality'; Label = 'tex_lod_scale_hd'; Desc = 'desc_tex_lod_scale_hd'; Choices = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2', '4') },
    @{ Key = 'tex_lod_scale_objects'; Section = 'quality'; Label = 'tex_lod_scale_objects'; Desc = 'desc_tex_lod_scale_objects'; Choices = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2', '4') },
    @{ Key = 'vrs_enabled'; Section = 'quality'; Label = 'vrs_enabled'; Desc = 'desc_vrs_enabled'; Choices = $script:ChoiceSwitch },
    @{ Key = 'async_compute_enabled'; Section = 'quality'; Label = 'async_compute_enabled'; Desc = 'desc_async_compute_enabled'; Choices = $script:ChoiceSwitch },
    @{ Key = 'transfer_queues_enabled'; Section = 'quality'; Label = 'transfer_queues_enabled'; Desc = 'desc_transfer_queues_enabled'; Choices = $script:ChoiceSwitch },
    @{ Key = 'picture_mode'; Section = 'adv_display'; Label = 'picture_mode'; Desc = 'desc_picture_mode'; Choices = @('default', 'series-s-fsr', 'series-s', '1080p-to-1440p', '1080p-fsr', 'native-1440p', 'series-x') },
    @{ Key = 'ultrawide'; Section = 'adv_display'; Label = 'ultrawide'; Desc = 'desc_ultrawide'; Choices = @('default', 'auto', 'on', 'off') },
    @{ Key = 'hdr_paper_white'; Section = 'adv_display'; Label = 'hdr_paper_white'; Desc = 'desc_hdr_paper_white'; Choices = @('default', '80', '100', '150', '203', '250', '300', '400', '500') },
    @{ Key = 'hdr_peak_nits'; Section = 'adv_display'; Label = 'hdr_peak_nits'; Desc = 'desc_hdr_peak_nits'; Choices = @('default', '400', '600', '800', '1000', '1500', '2000', '4000') },
    @{ Key = 'scaling_mode'; Section = 'adv_display'; Label = 'scaling_mode'; Desc = 'desc_scaling_mode'; Choices = @('default', '1/1', '1/2', '2/3', '3/4', '4/5', '5/6', '7/8', '9/10', '11/12', '14/15', '29/30') },
    @{ Key = 'taa'; Section = 'adv_display'; Label = 'taa'; Desc = 'desc_taa'; Choices = @('default', '0', '1', '2') },
    @{ Key = 'motion_blur_limit'; Section = 'adv_display'; Label = 'motion_blur_limit'; Desc = 'desc_motion_blur_limit'; Choices = @('default', '4', '8', '12', '16', '24', '32') },
    @{ Key = 'motion_blur_scale'; Section = 'adv_display'; Label = 'motion_blur_scale'; Desc = 'desc_motion_blur_scale'; Choices = @('default', '0.25', '0.5', '0.75', '1', '1.5', '2') },
    @{ Key = 'gamma'; Section = 'adv_display'; Label = 'gamma'; Desc = 'desc_gamma'; Choices = $script:ChoiceGamma },
    @{ Key = 'sync_interval'; Section = 'adv_display'; Label = 'sync_interval'; Desc = 'desc_sync_interval'; Choices = @('default', '1', '2', '3', '4') },
    @{ Key = 'panel_scale'; Section = 'adv_display'; Label = 'panel_scale'; Desc = 'desc_panel_scale'; Choices = @('default', '75%', '100%', '125%', '150%', '200%') },
    @{ Key = 'panel_shift'; Section = 'adv_display'; Label = 'panel_shift'; Desc = 'desc_panel_shift'; Choices = $script:ChoiceSwitch },
    @{ Key = 'start_picture'; Section = 'adv_display'; Label = 'start_picture'; Desc = 'desc_start_picture'; Choices = @('default', 'off', 'on') },
    @{ Key = 'draw_scale'; Section = 'adv_display'; Label = 'draw_scale'; Desc = 'desc_draw_scale'; Choices = $script:ChoiceDrawScale },
    @{ Key = 'crowd_density'; Section = 'adv_display'; Label = 'crowd_density'; Desc = 'desc_crowd_density'; Choices = $script:ChoiceDensity },
    @{ Key = 'traffic_density'; Section = 'adv_display'; Label = 'traffic_density'; Desc = 'desc_traffic_density'; Choices = $script:ChoiceDensity },
    @{ Key = 'antilag2_max_fps'; Section = 'adv_display'; Label = 'antilag2_max_fps'; Desc = 'desc_antilag2_max_fps'; Choices = @('default', 'off', '30', '40', '60', '90', '120', '144') },
    @{ Key = 'fg_own_multi_min_fps'; Section = 'adv_display'; Label = 'fg_own_multi_min_fps'; Desc = 'desc_fg_own_multi_min_fps'; Choices = @('default', '30', '40', '50', '60', '70') },
    @{ Key = 'cpu_profile'; Section = 'adv_display'; Label = 'cpu_profile'; Desc = 'desc_cpu_profile'; Choices = @('default', 'safe', 'aggressive') },
    @{ Key = 'core_v3'; Section = 'adv_display'; Label = 'core_v3'; Desc = 'desc_core_v3'; Choices = $script:ChoiceSwitch },
    @{ Key = 'core_v3_pipelines'; Section = 'adv_display'; Label = 'core_v3_pipelines'; Desc = 'desc_core_v3_pipelines'; Choices = $script:ChoiceSwitch },
    @{ Key = 'list_fence_early'; Section = 'adv_display'; Label = 'list_fence_early'; Desc = 'desc_list_fence_early'; Choices = @('default', '0', '256', '512', '1024') },
    @{ Key = 'list_fence_alarm_mb'; Section = 'adv_display'; Label = 'list_fence_alarm_mb'; Desc = 'desc_list_fence_alarm_mb'; Choices = @('default', '256', '512', '1024') },
    @{ Key = 'fg_vram_reserve_mb'; Section = 'adv_display'; Label = 'fg_vram_reserve_mb'; Desc = 'desc_fg_vram_reserve_mb'; Choices = @('default', '0', '128', '256', '384', '512') },
    @{ Key = 'depth_of_field'; Section = 'adv_display'; Label = 'depth_of_field'; Desc = 'desc_depth_of_field'; Choices = @('default', 'off', 'on') },
    @{ Key = 'vignette'; Section = 'adv_display'; Label = 'vignette'; Desc = 'desc_vignette'; Choices = @('default', 'off', 'on') },
    @{ Key = 'aim_vignette'; Section = 'adv_display'; Label = 'aim_vignette'; Desc = 'desc_aim_vignette'; Choices = @('default', 'off', 'on') },
    @{ Key = 'dark_edges'; Section = 'adv_display'; Label = 'dark_edges'; Desc = 'desc_dark_edges'; Choices = @('default', 'off', 'on') },
    @{ Key = 'heat_haze'; Section = 'adv_display'; Label = 'heat_haze'; Desc = 'desc_heat_haze'; Choices = @('default', 'off', 'on') },
    @{ Key = 'weather_fix'; Section = 'adv_display'; Label = 'weather_fix'; Desc = 'desc_weather_fix'; Choices = @('default', 'off', 'on') },
    @{ Key = 'skip_intro'; Section = 'adv_display'; Label = 'skip_intro'; Desc = 'desc_skip_intro'; Choices = @('default', 'off', 'on') },
    @{ Key = 'discord_presence'; Section = 'adv_display'; Label = 'discord_presence'; Desc = 'desc_discord_presence'; Choices = @('default', 'off', 'on') },
    @{ Key = 'first_person_fov'; Section = 'adv_display'; Label = 'first_person_fov'; Desc = 'desc_first_person_fov'; Choices = $script:ChoiceFov },
    @{ Key = 'language'; Section = 'adv_display'; Label = 'language'; Desc = 'desc_language'; Choices = @('default', 'en', 'es', 'fr') },
    @{ Key = 'bogdy_preset'; Section = 'adv_render'; Label = 'bogdy_preset'; Desc = 'desc_bogdy_preset'; Choices = @('default', 'off', 'ps5') },
    @{ Key = 'host_ray_tracing'; Section = 'adv_render'; Label = 'host_ray_tracing'; Desc = 'desc_host_ray_tracing'; Choices = @('default', 'hardware', 'off') },
    @{ Key = 'bvh_quality'; Section = 'adv_render'; Label = 'bvh_quality'; Desc = 'desc_bvh_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'rt_directional_shadows'; Section = 'adv_render'; Label = 'rt_directional_shadows'; Desc = 'desc_rt_directional_shadows'; Choices = $script:ChoiceQuality },
    @{ Key = 'rt_local_shadows'; Section = 'adv_render'; Label = 'rt_local_shadows'; Desc = 'desc_rt_local_shadows'; Choices = $script:ChoiceQuality },
    @{ Key = 'rt_lod_light_shadows'; Section = 'adv_render'; Label = 'rt_lod_light_shadows'; Desc = 'desc_rt_lod_light_shadows'; Choices = $script:ChoiceSwitch },
    @{ Key = 'rt_dynamic_shadows'; Section = 'adv_render'; Label = 'rt_dynamic_shadows'; Desc = 'desc_rt_dynamic_shadows'; Choices = $script:ChoiceSwitch },
    @{ Key = 'mirror_quality'; Section = 'adv_render'; Label = 'mirror_quality'; Desc = 'desc_mirror_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'volumetrics_quality'; Section = 'adv_render'; Label = 'volumetrics_quality'; Desc = 'desc_volumetrics_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'volumetrics_lighting_quality'; Section = 'adv_render'; Label = 'volumetrics_lighting_quality'; Desc = 'desc_volumetrics_lighting_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'volumetrics_raymarch_resolution_unclamped'; Section = 'adv_render'; Label = 'volumetrics_raymarch_resolution_unclamped'; Desc = 'desc_volumetrics_raymarch_resolution_unclamped'; Choices = $script:ChoiceSwitch },
    @{ Key = 'hair_gpu_memory_budget'; Section = 'adv_render'; Label = 'hair_gpu_memory_budget'; Desc = 'desc_hair_gpu_memory_budget'; Choices = $script:ChoiceQuality },
    @{ Key = 'damage_models_enabled'; Section = 'adv_render'; Label = 'damage_models_enabled'; Desc = 'desc_damage_models_enabled'; Choices = $script:ChoiceSwitch },
    @{ Key = 'decoration_resolution_shift'; Section = 'adv_render'; Label = 'decoration_resolution_shift'; Desc = 'desc_decoration_resolution_shift'; Choices = @('default', '0', '1', '2', '3') },
    @{ Key = 'tree_tessellation_enabled'; Section = 'adv_render'; Label = 'tree_tessellation_enabled'; Desc = 'desc_tree_tessellation_enabled'; Choices = $script:ChoiceSwitch },
    @{ Key = 'ssro_sample_count'; Section = 'adv_render'; Label = 'ssro_sample_count'; Desc = 'desc_ssro_sample_count'; Choices = @('default', '1', '2', '4', '8') },
    @{ Key = 'map_msaa'; Section = 'adv_render'; Label = 'map_msaa'; Desc = 'desc_map_msaa'; Choices = $script:ChoiceSwitch },
    @{ Key = 'timecycle_quality'; Section = 'adv_render'; Label = 'timecycle_quality'; Desc = 'desc_timecycle_quality'; Choices = $script:ChoiceQuality },
    @{ Key = 'lens_flares_screen_res_div_exponent'; Section = 'adv_render'; Label = 'lens_flares_screen_res_div_exponent'; Desc = 'desc_lens_flares_screen_res_div_exponent'; Choices = @('default', '0', '1', '2', '3', '4') },
    @{ Key = 'manual_mip_bias'; Section = 'adv_render'; Label = 'manual_mip_bias'; Desc = 'desc_manual_mip_bias'; Choices = @('default', '-2', '-1', '-0.5', '0', '0.5', '1') },
    @{ Key = 'grass_lod'; Section = 'adv_render'; Label = 'grass_lod'; Desc = 'desc_grass_lod'; Choices = $script:ChoiceLodScale },
    @{ Key = 'lod_scale'; Section = 'adv_render'; Label = 'lod_scale'; Desc = 'desc_lod_scale'; Choices = $script:ChoiceLodScale },
    @{ Key = 'small_cull_threshold'; Section = 'adv_render'; Label = 'small_cull_threshold'; Desc = 'desc_small_cull_threshold'; Choices = @('default', '0', '0.5', '1', '2', '4') },
    @{ Key = 'tex_lod_scale_mat_high'; Section = 'adv_render'; Label = 'tex_lod_scale_mat_high'; Desc = 'desc_tex_lod_scale_mat_high'; Choices = @('default', '0.0625', '0.125', '0.1875', '0.25', '0.375', '0.5', '1') },
    @{ Key = 'tex_lod_scale_mat_med'; Section = 'adv_render'; Label = 'tex_lod_scale_mat_med'; Desc = 'desc_tex_lod_scale_mat_med'; Choices = @('default', '0.125', '0.25', '0.375', '0.5', '0.75', '1', '2') },
    @{ Key = 'tex_lod_scale_mat_low'; Section = 'adv_render'; Label = 'tex_lod_scale_mat_low'; Desc = 'desc_tex_lod_scale_mat_low'; Choices = $script:ChoiceLodScale },
    @{ Key = 'tex_lod_scale_orphan_hd'; Section = 'adv_render'; Label = 'tex_lod_scale_orphan_hd'; Desc = 'desc_tex_lod_scale_orphan_hd'; Choices = $script:ChoiceLodScale },
    @{ Key = 'tex_lod_scale_slod1'; Section = 'adv_render'; Label = 'tex_lod_scale_slod1'; Desc = 'desc_tex_lod_scale_slod1'; Choices = @('default', '1', '2', '3', '4', '6', '8', '16') },
    @{ Key = 'tex_lod_scale_slod2'; Section = 'adv_render'; Label = 'tex_lod_scale_slod2'; Desc = 'desc_tex_lod_scale_slod2'; Choices = @('default', '2', '4', '6', '8', '12', '16', '32') },
    @{ Key = 'tex_lod_scale_slod3'; Section = 'adv_render'; Label = 'tex_lod_scale_slod3'; Desc = 'desc_tex_lod_scale_slod3'; Choices = @('default', '4', '8', '12', '16', '24', '32', '64') },
    @{ Key = 'tex_lod_scale_slod4'; Section = 'adv_render'; Label = 'tex_lod_scale_slod4'; Desc = 'desc_tex_lod_scale_slod4'; Choices = @('default', '8', '16', '24', '32', '48', '64', '128') },
    @{ Key = 'ds_triggers'; Section = 'adv_system'; Label = 'ds_triggers'; Desc = 'desc_ds_triggers'; Choices = @('default', 'on', 'off', 'auto') },
    @{ Key = 'ds_haptics'; Section = 'adv_system'; Label = 'ds_haptics'; Desc = 'desc_ds_haptics'; Choices = @('default', 'auto', 'on', 'off') },
    @{ Key = 'ds_lightbar'; Section = 'adv_system'; Label = 'ds_lightbar'; Desc = 'desc_ds_lightbar'; Choices = @('default', 'blue', 'red', 'amber', 'magenta', 'white', 'off') },
    @{ Key = 'ds_strength_left'; Section = 'adv_system'; Label = 'ds_strength_left'; Desc = 'desc_ds_strength_left'; Choices = @('default', 'strong', 'medium', 'weak', 'off') },
    @{ Key = 'ds_strength_right'; Section = 'adv_system'; Label = 'ds_strength_right'; Desc = 'desc_ds_strength_right'; Choices = @('default', 'medium', 'strong', 'weak', 'off') },
    @{ Key = 'pad_a'; Section = 'adv_system'; Label = 'pad_a'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_b'; Section = 'adv_system'; Label = 'pad_b'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_x'; Section = 'adv_system'; Label = 'pad_x'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_y'; Section = 'adv_system'; Label = 'pad_y'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_lb'; Section = 'adv_system'; Label = 'pad_lb'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_rb'; Section = 'adv_system'; Label = 'pad_rb'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_ls'; Section = 'adv_system'; Label = 'pad_ls'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_rs'; Section = 'adv_system'; Label = 'pad_rs'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_view'; Section = 'adv_system'; Label = 'pad_view'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_menu'; Section = 'adv_system'; Label = 'pad_menu'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_up'; Section = 'adv_system'; Label = 'pad_up'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_down'; Section = 'adv_system'; Label = 'pad_down'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_left'; Section = 'adv_system'; Label = 'pad_left'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad },
    @{ Key = 'pad_right'; Section = 'adv_system'; Label = 'pad_right'; Desc = 'desc_pad_button'; Choices = $script:ChoicePad }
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
        'auto' { return 'value_auto' }
        'low' { return 'value_low' }
        'medium' { return 'value_medium' }
        'high' { return 'value_high' }
        'ultra' { return 'value_ultra' }
        'windowed' { return 'value_windowed' }
        'borderless' { return 'value_borderless' }
        'unlimited' { return 'value_unlimited' }
        'max' { return 'value_max' }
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
        'safe' { return 'value_safe' }
        'aggressive' { return 'value_aggressive' }
        'hardware' { return 'value_hardware' }
        'strong' { return 'value_strong' }
        'medium' { return 'value_medium' }
        'weak' { return 'value_weak' }
        'blue' { return 'value_blue' }
        'red' { return 'value_red' }
        'amber' { return 'value_amber' }
        'magenta' { return 'value_magenta' }
        'white' { return 'value_white' }
        'vivid' { return 'value_vivid' }
        'neon' { return 'value_neon' }
        'cinematic' { return 'value_cinematic' }
        'cool' { return 'value_cool' }
        'warm' { return 'value_warm' }
    }
    return $null
}

function Format-Choice([string]$Value) {
    $key = Get-ChoiceLabelKey $Value
    if ($key) { return (T $key) }
    return $Value
}

function Ensure-ZipTypes {
    try { Add-Type -AssemblyName System.IO.Compression -ErrorAction Stop } catch { }
    try { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop } catch { }
}

function Get-BenchmarkDir([string]$StateDir) {
    return (Join-Path $StateDir 'benchmarks')
}

function Read-FrameCsv([string]$Path) {
    $rows = New-Object System.Collections.Generic.List[object]
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $rows.ToArray() }
    $text = ''
    try {
        $fs = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            $reader = New-Object System.IO.StreamReader($fs, [Text.Encoding]::UTF8)
            $text = $reader.ReadToEnd()
            $reader.Dispose()
        } finally { $fs.Dispose() }
    } catch { return $rows.ToArray() }
    $lines = $text -split "`n"
    if ($lines.Count -lt 2) { return $rows.ToArray() }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $headerLine = $lines[0]
    if ($headerLine.Length -gt 0 -and $headerLine[0] -eq [char]0xFEFF) { $headerLine = $headerLine.Substring(1) }
    $header = $headerLine.Trim() -split ','
    $iT = [Array]::IndexOf($header, 't_us')
    $iMs = [Array]::IndexOf($header, 'frame_ms')
    $iFg = [Array]::IndexOf($header, 'fg')
    $iWorld = [Array]::IndexOf($header, 'in_world')
    if ($iT -lt 0 -or $iMs -lt 0) { return $rows.ToArray() }
    for ($n = 1; $n -lt $lines.Count; $n++) {
        $line = $lines[$n].Trim()
        if (-not $line) { continue }
        $cols = $line -split ','
        if ($cols.Count -le [Math]::Max($iMs, $iT)) { continue }
        $t = 0.0; $ms = 0.0
        if (-not [double]::TryParse($cols[$iT], [Globalization.NumberStyles]::Float, $inv, [ref]$t)) { continue }
        if (-not [double]::TryParse($cols[$iMs], [Globalization.NumberStyles]::Float, $inv, [ref]$ms)) { continue }
        $world = $true
        if ($iWorld -ge 0 -and $cols.Count -gt $iWorld) {
            $wv = $cols[$iWorld].Trim().ToLowerInvariant()
            $world = ($wv -eq '1' -or $wv -eq 'true')
        }
        $fg = $false
        if ($iFg -ge 0 -and $cols.Count -gt $iFg) {
            $fv = $cols[$iFg].Trim().ToLowerInvariant()
            $fg = ($fv -eq '1' -or $fv -eq 'true')
        }
        $rows.Add([pscustomobject]@{ TUs = $t; FrameMs = $ms; InWorld = $world; Fg = $fg })
    }
    return $rows.ToArray()
}

function Get-CsvBenchmarkStats([string]$Path, [double]$DurationSeconds = 0, [bool]$RequireWorld = $true) {
    $rows = @(Read-FrameCsv $Path)
    if ($rows.Count -eq 0) { return $null }
    $worldRows = @($rows | Where-Object { $_.InWorld })
    if ($RequireWorld -and $worldRows.Count -eq 0) { return $null }
    $pool = if ($RequireWorld) { $worldRows } else { $rows }
    if ($pool.Count -lt 2) { return $null }
    $startUs = [double]$pool[0].TUs
    $endUs = if ($DurationSeconds -gt 0) { $startUs + ($DurationSeconds * 1000000.0) } else { [double]::MaxValue }
    $frameList = New-Object System.Collections.Generic.List[double]
    $fgCount = 0
    foreach ($r in $pool) {
        if ([double]$r.TUs -ge $startUs -and [double]$r.TUs -le $endUs -and [double]$r.FrameMs -gt 0) {
            $frameList.Add([double]$r.FrameMs)
            if ($r.Fg) { $fgCount++ }
        }
    }
    if ($frameList.Count -lt 2) { return $null }
    $frames = $frameList.ToArray()
    $sorted = [double[]]($frames.Clone())
    [Array]::Sort($sorted)
    $sum = 0.0
    foreach ($ms in $frames) { $sum += $ms }
    $avgFps = 1000.0 * $frames.Count / $sum
    $minFps = 1000.0 / $sorted[$sorted.Count - 1]
    $n1 = [Math]::Max(1, [int][Math]::Floor($sorted.Count * 0.01))
    $sum1 = 0.0
    for ($i = $sorted.Count - $n1; $i -lt $sorted.Count; $i++) { $sum1 += $sorted[$i] }
    $low1 = 1000.0 / ($sum1 / $n1)
    $n01 = [Math]::Max(1, [int][Math]::Floor($sorted.Count * 0.001))
    $sum01 = 0.0
    for ($i = $sorted.Count - $n01; $i -lt $sorted.Count; $i++) { $sum01 += $sorted[$i] }
    $low01 = 1000.0 / ($sum01 / $n01)
    $p99Index = [Math]::Min($sorted.Count - 1, [Math]::Max(0, [int][Math]::Ceiling(0.99 * $sorted.Count) - 1))
    $p99 = $sorted[$p99Index]
    return [pscustomobject]@{
        Frames = $frames.Count
        AvgFps = [Math]::Round($avgFps, 2)
        Low1Fps = [Math]::Round($low1, 2)
        Low01Fps = [Math]::Round($low01, 2)
        MinFps = [Math]::Round($minFps, 2)
        P99Ms = [Math]::Round($p99, 3)
        MaxFrameMs = [Math]::Round($sorted[-1], 3)
        Seconds = [Math]::Round($sum / 1000.0, 2)
        FgShare = [Math]::Round($fgCount / $frames.Count, 3)
    }
}

function Get-PresetRecommendation($Stats, [double]$VramPeakMB = 0, [double]$TempPeakC = 0, [double]$GpuMemoryMB = 0) {
    if (-not $Stats) { return @{ Preset = 'ps5'; ReasonKey = 'bench_reason_no_data' } }
    $avg = [double]$Stats.AvgFps
    $low = [double]$Stats.Low1Fps
    $vramRatio = 0.0
    if ($GpuMemoryMB -gt 0 -and $VramPeakMB -gt 0) { $vramRatio = $VramPeakMB / $GpuMemoryMB }
    if ($avg -lt 55 -or $low -lt 40 -or $TempPeakC -ge 84 -or $vramRatio -ge 0.90) {
        return @{ Preset = 'series-s'; ReasonKey = 'bench_reason_series_s' }
    }
    if ($avg -ge 85 -and $low -ge 60 -and ($TempPeakC -le 0 -or $TempPeakC -lt 80) -and ($vramRatio -eq 0 -or $vramRatio -lt 0.85)) {
        return @{ Preset = 'ps5-pro'; ReasonKey = 'bench_reason_ps5_pro' }
    }
    return @{ Preset = 'ps5'; ReasonKey = 'bench_reason_ps5' }
}

function Read-BenchData([string]$StateDir) {
    $out = @{ Results = @(); Batches = @() }
    $file = Join-Path (Get-BenchmarkDir $StateDir) 'results.json'
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $out }
    try {
        $doc = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($doc.PSObject.Properties.Name -contains 'results') { $out.Results = @($doc.results) }
        if ($doc.PSObject.Properties.Name -contains 'batches') { $out.Batches = @($doc.batches) }
    } catch { }
    return $out
}

function Write-BenchData([string]$StateDir, [object[]]$Results, [object[]]$Batches) {
    $dir = Get-BenchmarkDir $StateDir
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $file = Join-Path $dir 'results.json'
    $doc = [ordered]@{ schema = 2; results = @($Results); batches = @($Batches) }
    [IO.File]::WriteAllText($file, ($doc | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
}

function Load-BenchResults([string]$StateDir) {
    $data = Read-BenchData $StateDir
    return @($data.Results)
}

function Save-BenchResults([string]$StateDir, [object[]]$Results) {
    $data = Read-BenchData $StateDir
    Write-BenchData $StateDir $Results @($data.Batches)
}

function Load-BenchBatches([string]$StateDir) {
    $data = Read-BenchData $StateDir
    return @($data.Batches)
}

function Save-BenchBatch([string]$StateDir, $Batch) {
    $data = Read-BenchData $StateDir
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($b in @($data.Batches)) { if ($b) { $list.Add($b) } }
    $list.Add($Batch)
    $arr = $list.ToArray()
    if ($arr.Count -gt 20) { $arr = $arr[($arr.Count - 20)..($arr.Count - 1)] }
    Write-BenchData $StateDir @($data.Results) $arr
}

function Get-BenchSceneKey($Result) {
    $v = [string](Get-ObjectProp $Result 'scene' '')
    if ([string]::IsNullOrWhiteSpace($v)) { return 'unlabeled' }
    if ($script:BenchScenes -contains $v) { return $v }
    return 'unlabeled'
}

function Get-BenchSceneDisplay([string]$Key) {
    $k = $Key
    if ([string]::IsNullOrWhiteSpace($k)) { $k = 'unlabeled' }
    $tk = 'bench_scene_' + $k
    $text = T $tk
    if ($text -eq $tk) { return $k }
    return $text
}

function Get-BenchSceneNeighborIndex([object[]]$Results, [int]$FromIndex, [string]$SceneKey, [int]$Step, [int]$ExcludeIndex = -1) {
    if ($null -eq $Results) { return -1 }
    $count = $Results.Count
    if ($count -eq 0) { return -1 }
    $dir = if ($Step -lt 0) { -1 } else { 1 }
    for ($n = 1; $n -le $count; $n++) {
        $idx = (($FromIndex + $dir * $n) % $count + $count) % $count
        if ($idx -eq $ExcludeIndex) { continue }
        if ((Get-BenchSceneKey $Results[$idx]) -eq $SceneKey) { return $idx }
    }
    return -1
}

function Get-BenchInitialIndices([object[]]$Results) {
    if ($null -eq $Results) { return @{ A = 0; B = 0 } }
    $count = $Results.Count
    if ($count -eq 0) { return @{ A = 0; B = 0 } }
    $a = $count - 1
    $scene = Get-BenchSceneKey $Results[$a]
    $b = Get-BenchSceneNeighborIndex $Results $a $scene (-1) $a
    if ($b -lt 0) {
        if ($a -gt 0) { $b = $a - 1 } else { $b = $a }
    }
    return @{ A = $a; B = $b }
}

function Get-BenchBatchSummary([object[]]$Runs, [string]$Scene, [string]$BatchId, [double]$Duration) {
    if ($null -eq $Runs) { return $null }
    $count = $Runs.Count
    if ($count -eq 0) { return $null }
    $sumAvg = 0.0
    $sumLow = 0.0
    $worstLow = [double]::MaxValue
    $minAvg = [double]::MaxValue
    $maxAvg = [double]::MinValue
    $peakVram = 0.0
    $peakTemp = 0.0
    $peakPower = 0.0
    foreach ($r in $Runs) {
        $avg = Convert-InvDouble (Get-ObjectProp $r 'avg_fps' 0)
        $low = Convert-InvDouble (Get-ObjectProp $r 'low1_fps' 0)
        $vram = Convert-InvDouble (Get-ObjectProp $r 'vram_peak_mb' 0)
        $temp = Convert-InvDouble (Get-ObjectProp $r 'temp_peak_c' 0)
        $power = Convert-InvDouble (Get-ObjectProp $r 'power_peak_w' 0)
        $sumAvg = $sumAvg + $avg
        $sumLow = $sumLow + $low
        if ($low -lt $worstLow) { $worstLow = $low }
        if ($avg -lt $minAvg) { $minAvg = $avg }
        if ($avg -gt $maxAvg) { $maxAvg = $avg }
        if ($vram -gt $peakVram) { $peakVram = $vram }
        if ($temp -gt $peakTemp) { $peakTemp = $temp }
        if ($power -gt $peakPower) { $peakPower = $power }
    }
    $meanAvg = $sumAvg / $count
    $meanLow = $sumLow / $count
    $spread = $maxAvg - $minAvg
    $score = 0.0
    if ($meanAvg -gt 0) {
        $score = 100.0 * (1.0 - ($spread / $meanAvg))
        if ($score -lt 0) { $score = 0.0 }
        if ($score -gt 100) { $score = 100.0 }
    }
    return [ordered]@{
        id = ('batch-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
        date = (Get-Date).ToString('o')
        scene = $Scene
        batch_id = $BatchId
        runs = $count
        duration_s = $Duration
        avg_fps = [Math]::Round($meanAvg, 2)
        low1_fps = [Math]::Round($meanLow, 2)
        worst_low1_fps = [Math]::Round($worstLow, 2)
        vram_peak_mb = [Math]::Round($peakVram, 1)
        temp_peak_c = [Math]::Round($peakTemp, 1)
        power_peak_w = [Math]::Round($peakPower, 1)
        avg_fps_spread = [Math]::Round($spread, 2)
        consistency_score = [Math]::Round($score, 1)
    }
}

function Format-BenchBatchSummary($Batch) {
    if (-not $Batch) { return '' }
    $runs = [string](Get-ObjectProp $Batch 'runs' 0)
    $scene = Get-BenchSceneDisplay ([string](Get-ObjectProp $Batch 'scene' ''))
    $avg = Format-Inv (Get-ObjectProp $Batch 'avg_fps' 0) 1
    $low = Format-Inv (Get-ObjectProp $Batch 'low1_fps' 0) 1
    $worst = Format-Inv (Get-ObjectProp $Batch 'worst_low1_fps' 0) 1
    $vram = Format-BenchValue (Get-ObjectProp $Batch 'vram_peak_mb' 0) 0 ' MB' $false
    $temp = Format-BenchValue (Get-ObjectProp $Batch 'temp_peak_c' 0) 1 ' C' $false
    $score = Format-Inv (Get-ObjectProp $Batch 'consistency_score' 0) 1
    $spread = Format-Inv (Get-ObjectProp $Batch 'avg_fps_spread' 0) 1
    return (Format-Text (T 'bench_batch_format') @($runs, $scene, $avg, $low, $worst, $vram, $temp, $score, $spread))
}

function Get-GpuInfo {
    $gpu = $null
    try {
        $gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'Radeon|AMD' } | Select-Object -First 1
        if (-not $gpu) { $gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1 }
    } catch { }
    $memoryMB = 0
    try {
        $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        $largest = 0L
        foreach ($key in (Get-ChildItem -LiteralPath $class -ErrorAction SilentlyContinue)) {
            $value = $null
            try { $value = Get-ItemPropertyValue -LiteralPath $key.PSPath -Name 'HardwareInformation.qwMemorySize' -ErrorAction Stop } catch { continue }
            if ($value -is [byte[]]) { $value = [BitConverter]::ToInt64($value, 0) }
            if ($value -and [int64]$value -gt $largest) { $largest = [int64]$value }
        }
        $memoryMB = [int]([int64]($largest / 1MB))
    } catch { }
    if ($memoryMB -le 0 -and $gpu -and $gpu.AdapterRAM) { $memoryMB = [int]([double]$gpu.AdapterRAM / 1MB) }
    $name = 'Unknown GPU'
    $driver = ''
    if ($gpu) { $name = [string]$gpu.Name; $driver = [string]$gpu.DriverVersion }
    return @{ Name = $name; Driver = $driver; MemoryMB = $memoryMB }
}

function Get-SensorSample {
    $sample = @{ VramMB = $null; VramSource = 'N/A'; TempC = $null; TempSource = 'N/A'; PowerW = $null; PowerSource = 'N/A' }
    try {
        $counter = Get-Counter '\GPU Adapter Memory(*)\Dedicated Usage' -ErrorAction SilentlyContinue
        $vals = @($counter.CounterSamples | ForEach-Object { [double]$_.CookedValue })
        if ($vals.Count -gt 0) {
            $sample.VramMB = [Math]::Round((($vals | Measure-Object -Maximum).Maximum) / 1MB, 1)
            $sample.VramSource = 'Windows GPU Adapter Memory'
        }
    } catch { }
    try {
        $sensors = @(Get-CimInstance -Namespace 'root/LibreHardwareMonitor' -ClassName Sensor -ErrorAction SilentlyContinue)
        if ($sensors.Count -gt 0) {
            $temps = @($sensors | Where-Object { $_.SensorType -eq 'Temperature' -and $_.Name -match 'GPU|Core' } | ForEach-Object { [double]$_.Value } | Where-Object { $_ -gt 0 })
            if ($temps.Count -gt 0) {
                $sample.TempC = [Math]::Round((($temps | Measure-Object -Maximum).Maximum), 1)
                $sample.TempSource = 'LibreHardwareMonitor'
            }
            $powers = @($sensors | Where-Object { $_.SensorType -eq 'Power' -and $_.Name -match 'GPU|Package' } | ForEach-Object { [double]$_.Value } | Where-Object { $_ -gt 0 })
            if ($powers.Count -gt 0) {
                $sample.PowerW = [Math]::Round((($powers | Measure-Object -Maximum).Maximum), 1)
                $sample.PowerSource = 'LibreHardwareMonitor'
            }
        }
    } catch { }
    if ($null -eq $sample.TempC) {
        try {
            $zones = @(Get-CimInstance -Namespace 'root/wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)
            $temps = @($zones | ForEach-Object { ([double]$_.CurrentTemperature / 10.0) - 273.15 } | Where-Object { $_ -gt 10 -and $_ -lt 120 })
            if ($temps.Count -gt 0) {
                $sample.TempC = [Math]::Round((($temps | Measure-Object -Maximum).Maximum), 1)
                $sample.TempSource = 'ACPI thermal zone'
            }
        } catch { }
    }
    if ($null -eq $sample.TempC) {
        try {
            $counter = Get-Counter '\Thermal Zone Information(*)\Temperature' -ErrorAction SilentlyContinue
            $temps = @($counter.CounterSamples | ForEach-Object {
                    $v = [double]$_.CookedValue
                    if ($v -gt 150) { $v = $v - 273.15 }
                    $v
                } | Where-Object { $_ -gt 10 -and $_ -lt 120 })
            if ($temps.Count -gt 0) {
                $sample.TempC = [Math]::Round((($temps | Measure-Object -Maximum).Maximum), 1)
                $sample.TempSource = 'Windows Thermal Zone'
            }
        } catch { }
    }
    if ($null -eq $sample.PowerW) {
        try {
            $counter = Get-Counter '\Power Meter(*)\Power' -ErrorAction SilentlyContinue
            $vals = @($counter.CounterSamples | ForEach-Object { [double]$_.CookedValue } | Where-Object { $_ -gt 0 })
            if ($vals.Count -gt 0) {
                $raw = ($vals | Measure-Object -Maximum).Maximum
                if ($raw -gt 2000) { $raw = $raw / 1000.0 }
                $sample.PowerW = [Math]::Round($raw, 1)
                $sample.PowerSource = 'Windows Power Meter'
            }
        } catch { }
    }
    return $sample
}

function Get-LogsDirectory([string]$LocalAppData) {
    return (Join-Path $LocalAppData 'VIctoryBogdy\amd-preload-v1\logs')
}

function Get-CrashMarkers([string]$Text) {
    $markers = New-Object System.Collections.Generic.List[string]
    $excerpt = New-Object System.Collections.Generic.List[string]
    $patterns = @('DXGI_ERROR_DEVICE_REMOVED', 'DXGI_ERROR_DEVICE_HUNG', 'DXGI_ERROR_DEVICE_RESET', '0x887A0005', '0x887A0006', 'host GPU device removed', 'stall: no frame begun', 'PageFault', 'page fault', 'DRED', 'DEVICE_HUNG', 'MAKE_RESIDENT')
    $dredPatterns = @('DRED', 'PageFault', 'page fault', 'DEVICE_REMOVED', 'DEVICE_HUNG', '0x887A0005', '0x887A0006', 'host GPU device removed', 'stall: no frame begun', 'breadcrumb', 'DeviceRemovedReason')
    $lines = @($Text -split "`n")
    foreach ($raw in $lines) {
        $line = $raw.Trim()
        if (-not $line) { continue }
        $hit = $false
        foreach ($p in $patterns) { if ($line -match [regex]::Escape($p)) { $hit = $true; break } }
        if ($hit) {
            if ($markers.Count -lt 12 -and -not $markers.Contains($line)) { $markers.Add($line) }
            if ($excerpt.Count -lt 80) { $excerpt.Add($line) }
            continue
        }
        foreach ($p in $dredPatterns) {
            if ($line -match [regex]::Escape($p)) {
                if ($excerpt.Count -lt 80) { $excerpt.Add($line) }
                break
            }
        }
    }
    return @{ Found = ($markers.Count -gt 0); Markers = $markers.ToArray(); Excerpt = $excerpt.ToArray() }
}

function Find-LatestCrash([string]$LogsDir, [datetime]$Since = ([datetime]::MinValue)) {
    if (-not (Test-Path -LiteralPath $LogsDir -PathType Container)) { return @{ Detected = $false; LogPath = ''; ExitCode = $null; ExitHex = ''; Markers = @(); Excerpt = @(); Dred = $false } }
    $logs = @(Get-ChildItem -LiteralPath $LogsDir -Filter '*-runtime.log' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $Since } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 5)
    $latest = $null
    foreach ($log in $logs) {
        $tail = ''
        try {
            $fs = [IO.File]::Open($log.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
            try {
                $start = [Math]::Max([long]0, $fs.Length - (2MB))
                $fs.Position = $start
                $buf = New-Object byte[] ([int]($fs.Length - $start))
                $read = $fs.Read($buf, 0, $buf.Length)
                $tail = [Text.Encoding]::UTF8.GetString($buf, 0, $read)
            } finally { $fs.Dispose() }
        } catch { }
        $markers = Get-CrashMarkers $tail
        $exitCode = $null
        $exitHex = ''
        $exitPath = $log.FullName + '.exit.json'
        if (Test-Path -LiteralPath $exitPath -PathType Leaf) {
            try {
                $ex = [IO.File]::ReadAllText($exitPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
                if ($ex.PSObject.Properties.Name -contains 'ExitCode') { $exitCode = [long]$ex.ExitCode }
                if ($ex.PSObject.Properties.Name -contains 'ExitCodeHex') { $exitHex = [string]$ex.ExitCodeHex }
            } catch { }
        }
        $nonZero = (Test-CrashExitCode $exitCode)
        $detected = $markers.Found -or $nonZero
        $info = @{ Detected = $detected; LogPath = $log.FullName; ExitCode = $exitCode; ExitHex = $exitHex; Markers = $markers.Markers; Excerpt = $markers.Excerpt; Dred = ($tail -match 'DRED|PageFault|page fault|DEVICE_HUNG|DEVICE_REMOVED|0x887A000') }
        if (-not $latest) { $latest = $info }
        if ($detected) { return $info }
    }
    if ($latest) { return $latest }
    return @{ Detected = $false; LogPath = ''; ExitCode = $null; ExitHex = ''; Markers = @(); Excerpt = @(); Dred = $false }
}

function Test-CrashExitCode($Code) {
    if ($null -eq $Code) { return $false }
    $masked = [long]$Code
    if ($masked -lt 0) { $masked += 4294967296 }
    return ($masked -ne 0 -and $masked -ne 3221225786)
}

function New-CrashReport($Crash, [string]$StateDir, [string]$GameDir, [string]$LauncherVersion, [string]$SettingsSummary, [string]$GpuName) {
    if (-not $Crash -or -not $Crash.Detected) { return $null }
    $dir = Join-Path $StateDir 'recovery\reports'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $base = [IO.Path]::GetFileNameWithoutExtension([IO.Path]::GetFileName([string]$Crash.LogPath))
    if ([string]::IsNullOrWhiteSpace($base)) { $base = Get-Date -Format 'yyyyMMdd-HHmmss' }
    $report = Join-Path $dir ("crash-$base.txt")
    if (Test-Path -LiteralPath $report -PathType Leaf) { return $report }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('cyberpunk-rdna2 automatic crash / DRED report')
    $lines.Add('Generated: ' + (Get-Date).ToString('o'))
    $lines.Add('Launcher: ' + $LauncherVersion)
    $lines.Add('Game folder: ' + $GameDir)
    $lines.Add('GPU: ' + $GpuName)
    $lines.Add('Log: ' + $Crash.LogPath)
    $lines.Add('Detected crash/DRED: ' + [string]$Crash.Detected)
    $lines.Add('DRED markers: ' + [string]$Crash.Dred)
    if ($null -ne $Crash.ExitCode) { $lines.Add('Exit code: ' + [string]$Crash.ExitCode + ' ' + [string]$Crash.ExitHex) }
    $lines.Add('Markers:')
    foreach ($m in @($Crash.Markers)) { $lines.Add('  ' + $m) }
    $lines.Add('Settings snapshot:')
    $lines.Add('  ' + $SettingsSummary)
    $lines.Add('Log excerpt:')
    foreach ($l in @($Crash.Excerpt)) { $lines.Add('  ' + $l) }
    [IO.File]::WriteAllText($report, ($lines -join "`r`n") + "`r`n", [Text.UTF8Encoding]::new($false))
    try {
        $json = [ordered]@{
            generated = (Get-Date).ToString('o'); launcher = $LauncherVersion; game_folder = $GameDir; gpu = $GpuName;
            log = $Crash.LogPath; detected = $Crash.Detected; dred = $Crash.Dred; exit_code = $Crash.ExitCode; exit_hex = $Crash.ExitHex;
            markers = @($Crash.Markers); excerpt = @($Crash.Excerpt); settings = $SettingsSummary
        }
        [IO.File]::WriteAllText(([IO.Path]::ChangeExtension($report, '.json')), ($json | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
    } catch { }
    return $report
}

function Get-DataDirectory([string]$LocalAppData) { return (Join-Path $LocalAppData 'VIctoryBogdy\data') }

function Get-CacheDirectory([string]$LocalAppData) {
    $homeDir = Join-Path $LocalAppData 'VIctoryBogdy'
    $note = Join-Path $homeDir 'launcher-cache-dir.txt'
    if (Test-Path -LiteralPath $note -PathType Leaf) {
        try {
            $chosen = ([IO.File]::ReadAllText($note)).Trim()
            if ($chosen -and (Split-Path -Leaf $chosen) -eq 'bogdy-cache' -and (Test-Path -LiteralPath (Split-Path -Parent $chosen) -PathType Container)) {
                return $chosen
            }
        } catch { }
    }
    return (Join-Path $homeDir 'bogdy-cache')
}

function Add-DirectoryToZip($Zip, [string]$SourceDir, [string]$Prefix) {
    if (-not (Test-Path -LiteralPath $SourceDir -PathType Container)) { return 0 }
    $root = (Resolve-Path -LiteralPath $SourceDir).Path.TrimEnd('\')
    $count = 0
    $files = @(Get-ChildItem -LiteralPath $SourceDir -Recurse -File -ErrorAction SilentlyContinue)
    foreach ($file in $files) {
        $rel = $file.FullName.Substring($root.Length).TrimStart('\').Replace('\', '/')
        $entryName = $Prefix + '/' + $rel
        try {
            $entry = $Zip.CreateEntry($entryName, [IO.Compression.CompressionLevel]::Fastest)
            $out = $entry.Open()
            $in = [IO.File]::OpenRead($file.FullName)
            try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
            $count++
        } catch { }
    }
    return $count
}

function New-RecoveryBackup([string]$DataDir, [string]$CacheDir, [string]$BackupDir, [string]$VersionLabel = '', [switch]$Auto) {
    Ensure-ZipTypes
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    if ($Auto) { $zipPath = Join-Path $BackupDir ("recovery-auto-$stamp.zip") }
    else { $zipPath = Join-Path $BackupDir ("recovery-$stamp.zip") }
    $zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $dataCount = Add-DirectoryToZip $zip $DataDir 'data'
        $cacheCount = Add-DirectoryToZip $zip $CacheDir 'cache'
        $manifest = [ordered]@{
            schema = 1; created = (Get-Date).ToString('o'); version = $VersionLabel; auto = [bool]$Auto;
            data_path = $DataDir; cache_path = $CacheDir; data_files = $dataCount; cache_files = $cacheCount
        }
        $entry = $zip.CreateEntry('backup.json')
        $writer = New-Object System.IO.StreamWriter($entry.Open(), [Text.UTF8Encoding]::new($false))
        try { $writer.Write(($manifest | ConvertTo-Json -Depth 4)) } finally { $writer.Dispose() }
    } finally { $zip.Dispose() }
    return @{ Path = $zipPath; DataFiles = $dataCount; CacheFiles = $cacheCount; Auto = [bool]$Auto }
}

function Restore-RecoveryBackup([string]$ZipPath, [string]$DataDir, [string]$CacheDir) {
    Ensure-ZipTypes
    if (-not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw "Backup not found: $ZipPath" }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $renamed = @()
    foreach ($dir in @($DataDir, $CacheDir)) {
        if (Test-Path -LiteralPath $dir -PathType Container) {
            $bak = "$dir.before-restore-$stamp"
            Rename-Item -LiteralPath $dir -NewName (Split-Path -Leaf $bak)
            $renamed += @{ Dir = $dir; Bak = $bak }
        }
    }
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
        try {
            $count = 0
            foreach ($entry in $zip.Entries) {
                $name = $entry.FullName.Replace('\', '/')
                if ($name -eq 'backup.json' -or $name.EndsWith('/')) { continue }
                $root = $null
                $rest = $null
                if ($name.StartsWith('data/')) { $root = $DataDir; $rest = $name.Substring(5) }
                elseif ($name.StartsWith('cache/')) { $root = $CacheDir; $rest = $name.Substring(6) }
                else { continue }
                if ([string]::IsNullOrWhiteSpace($rest) -or $rest.Contains('..')) { continue }
                $target = Join-Path $root ($rest.Replace('/', '\'))
                $fullRoot = [IO.Path]::GetFullPath($root + '\')
                $fullTarget = [IO.Path]::GetFullPath($target)
                if (-not $fullTarget.StartsWith($fullRoot, [StringComparison]::OrdinalIgnoreCase)) { continue }
                $parent = Split-Path -Parent $fullTarget
                if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
                $in = $entry.Open()
                $out = [IO.File]::Create($fullTarget)
                try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
                $count++
            }
        } finally { $zip.Dispose() }
    } catch {
        foreach ($pair in $renamed) {
            if (Test-Path -LiteralPath $pair.Dir) { Remove-Item -LiteralPath $pair.Dir -Recurse -Force -ErrorAction SilentlyContinue }
            if (Test-Path -LiteralPath $pair.Bak) { Rename-Item -LiteralPath $pair.Bak -NewName (Split-Path -Leaf $pair.Dir) -ErrorAction SilentlyContinue }
        }
        throw
    }
    return @{ Restored = $count; Renamed = $renamed }
}

$script:VersionItems = @(
    'victory-amd.exe', 'build-info.json', 'release-info.json', 'shader-replace', 'shader-replace-amd', 'scripts',
    'cyberpunk-rdna2-launcher.ps1', 'cyberpunk-rdna2-launcher.exe', 'CYBERPUNK-RDNA2-LAUNCHER.cmd', 'launcher',
    'mods\BogdyMenu\themes\cyberpunk-rdna2.ini', 'mods\BogdyMenu\themes\cyberpunk-rdna2',
    'mods\BogdyMunu\themes\cyberpunk-rdna2.ini', 'mods\BogdyMunu\themes\cyberpunk-rdna2'
)

function Copy-VersionFiles([string]$SourceRoot, [string]$DestDir, [switch]$IncludeLegacy) {
    New-Item -ItemType Directory -Force -Path $DestDir | Out-Null
    $count = 0
    foreach ($rel in $script:VersionItems) {
        if (-not $IncludeLegacy -and $rel -match '^mods\\BogdyMunu' -and (Test-Path -LiteralPath (Join-Path $SourceRoot 'mods\BogdyMenu'))) { continue }
        $from = Join-Path $SourceRoot $rel
        if (-not (Test-Path -LiteralPath $from)) { continue }
        $to = Join-Path $DestDir $rel
        $parent = Split-Path -Parent $to
        if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
        $count++
    }
    return $count
}

function Save-HealthySnapshot([string]$LauncherRoot, [string]$StateDir, [string]$VersionLabel) {
    $healthy = Join-Path $StateDir 'healthy'
    $temp = Join-Path $StateDir ('healthy.new-' + [guid]::NewGuid().ToString('N'))
    $files = Join-Path $temp 'files'
    $count = Copy-VersionFiles $LauncherRoot $files
    if ($count -eq 0) { throw 'No version files found to snapshot.' }
    $manifest = [ordered]@{
        schema = 1; created = (Get-Date).ToString('o'); version = $VersionLabel;
        build_info = $(if (Test-Path -LiteralPath (Join-Path $LauncherRoot 'build-info.json') -PathType Leaf) { try { [IO.File]::ReadAllText((Join-Path $LauncherRoot 'build-info.json')) | ConvertFrom-Json } catch { $null } } else { $null });
        items = @($script:VersionItems); copied = $count
    }
    [IO.File]::WriteAllText((Join-Path $temp 'manifest.json'), ($manifest | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
    if (Test-Path -LiteralPath $healthy) {
        $oldDir = Join-Path $StateDir 'recovery'
        New-Item -ItemType Directory -Force -Path $oldDir | Out-Null
        $oldTarget = Join-Path $oldDir ('healthy-old-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        if (Test-Path -LiteralPath $oldTarget) { Remove-Item -LiteralPath $oldTarget -Recurse -Force }
        Move-Item -LiteralPath $healthy -Destination $oldTarget
    }
    Move-Item -LiteralPath $temp -Destination $healthy
    return $manifest
}

function Get-HealthyInfo([string]$StateDir) {
    $manifest = Join-Path $StateDir 'healthy\manifest.json'
    if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { return $null }
    try { return [IO.File]::ReadAllText($manifest, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { return $null }
}

function Restore-HealthySnapshot([string]$LauncherRoot, [string]$StateDir) {
    $healthyFiles = Join-Path $StateDir 'healthy\files'
    if (-not (Test-Path -LiteralPath $healthyFiles -PathType Container)) { throw 'No healthy version snapshot found.' }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $backupDir = Join-Path $StateDir ('recovery\pre-rollback-' + $stamp)
    $null = Copy-VersionFiles $LauncherRoot $backupDir
    $copied = 0
    $hasMenu = Test-Path -LiteralPath (Join-Path $healthyFiles 'mods\BogdyMenu')
    foreach ($rel in $script:VersionItems) {
        if ($rel -match '^mods\\BogdyMunu' -and $hasMenu) { continue }
        $from = Join-Path $healthyFiles $rel
        if (-not (Test-Path -LiteralPath $from)) { continue }
        $to = Join-Path $LauncherRoot $rel
        if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
        $parent = Split-Path -Parent $to
        if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
        $copied++
    }
    if ($copied -eq 0) { throw 'Healthy version snapshot is empty.' }
    return $backupDir
}

function Get-PathSha256Hex([string]$Path) {
    # .NET hashing instead of the Get-FileHash cmdlet: the cmdlet can block
    # indefinitely on antivirus scanning of a freshly written archive, which
    # hung the launcher's update checks on some machines.
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try { return ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() }
        finally { $stream.Dispose() }
    } finally { $sha.Dispose() }
}

function Get-PathFileHashes([string]$Path) {
    $map = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $map }
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $map[''] = Get-PathSha256Hex $Path
        return $map
    }
    $root = (Resolve-Path -LiteralPath $Path).Path.TrimEnd('\')
    $files = @(Get-ChildItem -LiteralPath $Path -Recurse -File -ErrorAction SilentlyContinue)
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($root.Length).TrimStart('\').Replace('\', '/').ToLowerInvariant()
        $map[$rel] = Get-PathSha256Hex $f.FullName
    }
    return $map
}

function Compare-PathHash([string]$SourcePath, [string]$DestPath) {
    if (-not (Test-Path -LiteralPath $SourcePath)) { return $false }
    if (-not (Test-Path -LiteralPath $DestPath)) { return $false }
    $a = Get-PathFileHashes $SourcePath
    $b = Get-PathFileHashes $DestPath
    if ($a.Count -ne $b.Count) { return $false }
    foreach ($k in @($a.Keys)) {
        if (-not $b.ContainsKey($k)) { return $false }
        if ([string]$a[$k] -ne [string]$b[$k]) { return $false }
    }
    return $true
}

function Restore-VersionItems([string]$BackupDir, [string]$DestRoot, [object[]]$Items) {
    $restored = 0
    foreach ($relObj in @($Items)) {
        $rel = [string]$relObj
        if ([string]::IsNullOrWhiteSpace($rel)) { continue }
        $to = Join-Path $DestRoot $rel
        if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
        $from = Join-Path $BackupDir $rel
        if (Test-Path -LiteralPath $from) {
            $parent = Split-Path -Parent $to
            if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
            Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
            $restored++
        }
    }
    return $restored
}

function Expand-UpdateStagingZip([string]$ZipPath, [string]$StagingDir) {
    Ensure-ZipTypes
    if ([string]::IsNullOrWhiteSpace($ZipPath) -or -not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw 'Update package not found.' }
    if (Test-Path -LiteralPath $StagingDir) { Remove-Item -LiteralPath $StagingDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $StagingDir | Out-Null
    $rootFull = [IO.Path]::GetFullPath($StagingDir).TrimEnd('\') + '\'
    $zip = $null
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
        $count = 0
        foreach ($entry in $zip.Entries) {
            $name = $entry.FullName.Replace('\', '/')
            if ($name.EndsWith('/')) { continue }
            if ($name.StartsWith('/') -or $name -match '^[A-Za-z]:' -or (($name -split '/') -contains '..') -or $name.Contains("`0")) {
                throw ("Unsafe path in update package: " + $name)
            }
            $target = Join-Path $StagingDir ($name.Replace('/', '\'))
            $fullTarget = [IO.Path]::GetFullPath($target)
            if (-not $fullTarget.StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) { throw ("Unsafe path in update package: " + $name) }
            $parent = Split-Path -Parent $fullTarget
            if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
            $in = $entry.Open()
            $out = [IO.File]::Create($fullTarget)
            try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
            $count++
        }
        if ($count -eq 0) { throw 'Update package is empty.' }
    } finally {
        if ($zip) { $zip.Dispose() }
    }
    $sourceRoot = $StagingDir
    if (-not (Test-Path -LiteralPath (Join-Path $StagingDir 'victory-amd.exe') -PathType Leaf)) {
        $dirs = @(Get-ChildItem -LiteralPath $StagingDir -Directory -ErrorAction SilentlyContinue)
        $files = @(Get-ChildItem -LiteralPath $StagingDir -File -ErrorAction SilentlyContinue)
        if ($dirs.Count -eq 1 -and $files.Count -eq 0 -and (Test-Path -LiteralPath (Join-Path $dirs[0].FullName 'victory-amd.exe') -PathType Leaf)) {
            $sourceRoot = $dirs[0].FullName
        }
    }
    return $sourceRoot
}

function Test-UpdateStagingRoot([string]$SourceRoot) {
    if ([string]::IsNullOrWhiteSpace($SourceRoot)) { return $false }
    $exe = Join-Path $SourceRoot 'victory-amd.exe'
    $ps1 = Join-Path $SourceRoot 'cyberpunk-rdna2-launcher.ps1'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { return $false }
    if (-not (Test-Path -LiteralPath $ps1 -PathType Leaf)) { return $false }
    try {
        if ((Get-Item -LiteralPath $exe).Length -le 0 -or (Get-Item -LiteralPath $ps1).Length -le 0) { return $false }
    } catch { return $false }
    return ((Test-Path -LiteralPath (Join-Path $SourceRoot 'release-info.json') -PathType Leaf) -or (Test-Path -LiteralPath (Join-Path $SourceRoot 'build-info.json') -PathType Leaf))
}

function Install-UpdateFromZip([string]$ZipPath, [string]$LauncherRoot, [string]$StateDir, [string]$CurrentVersion, [string]$ExpectedTag = '', [string]$ExpectedSha256 = '') {
    Ensure-ZipTypes
    if ([string]::IsNullOrWhiteSpace($ZipPath) -or -not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw 'Update package not found.' }
    if (-not [string]::IsNullOrWhiteSpace($ExpectedSha256)) {
        $actualZipSha = Get-FileSha256 $ZipPath
        if ($actualZipSha -ne $ExpectedSha256.ToLowerInvariant()) { throw 'Update package SHA-256 verification failed.' }
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $stagingParent = Join-Path $StateDir 'updates\staging'
    $stagingDir = Join-Path $stagingParent ('update-' + $stamp + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        $sourceRoot = Expand-UpdateStagingZip $ZipPath $stagingDir
        if (-not (Test-UpdateStagingRoot $sourceRoot)) { throw 'Update package does not contain the required version files.' }
        if (-not [string]::IsNullOrWhiteSpace($ExpectedTag)) {
            $relInfoPath = Join-Path $sourceRoot 'release-info.json'
            if (Test-Path -LiteralPath $relInfoPath -PathType Leaf) {
                $doc = $null
                try { $doc = [IO.File]::ReadAllText($relInfoPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { throw 'Update package release-info.json is invalid.' }
                $tag = [string](Get-ObjectProp $doc 'tag' '')
                if ($tag -and $tag -ne $ExpectedTag) { throw ("Update package tag mismatch: " + $tag + " != " + $ExpectedTag) }
            }
        }
        $preDir = Join-Path $StateDir ('recovery\pre-update-' + $stamp)
        $preCount = Copy-VersionFiles $LauncherRoot $preDir -IncludeLegacy
        $healthyVersion = $CurrentVersion
        if ([string]::IsNullOrWhiteSpace($healthyVersion)) { $healthyVersion = $script:VersionLabel }
        if ($preCount -gt 0) {
            $null = Save-HealthySnapshot $LauncherRoot $StateDir $healthyVersion
        } else {
            # Standalone launcher folder: there are no older version files to snapshot yet.
            New-Item -ItemType Directory -Force -Path $preDir | Out-Null
        }
        $touched = New-Object System.Collections.Generic.List[string]
        $hasMenu = Test-Path -LiteralPath (Join-Path $sourceRoot 'mods\BogdyMenu')
        try {
            foreach ($rel in $script:VersionItems) {
                if ($rel -match '^mods\\BogdyMunu' -and $hasMenu) { continue }
                $from = Join-Path $sourceRoot $rel
                if (-not (Test-Path -LiteralPath $from)) { continue }
                $touched.Add([string]$rel)
                $to = Join-Path $LauncherRoot $rel
                if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
                $parent = Split-Path -Parent $to
                if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
                Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
            }
            if ($touched.Count -eq 0) { throw 'No version files were found in the update package.' }
            foreach ($rel in $touched.ToArray()) {
                $from = Join-Path $sourceRoot ([string]$rel)
                $to = Join-Path $LauncherRoot ([string]$rel)
                if (-not (Compare-PathHash $from $to)) { throw ("File verification failed after install: " + [string]$rel) }
            }
            if (-not (Test-Path -LiteralPath (Join-Path $LauncherRoot 'victory-amd.exe') -PathType Leaf)) { throw 'Installed engine file is missing.' }
            if (-not (Test-Path -LiteralPath (Join-Path $LauncherRoot 'cyberpunk-rdna2-launcher.ps1') -PathType Leaf)) { throw 'Installed launcher file is missing.' }
        } catch {
            $installErr = $_.Exception.Message
            $rollbackErr = ''
            try { $null = Restore-VersionItems $preDir $LauncherRoot $touched.ToArray() } catch { $rollbackErr = $_.Exception.Message }
            if ($rollbackErr) { throw ('Update install failed and rollback had an error: ' + $installErr + ' / ' + $rollbackErr) }
            throw ('Update install failed and was rolled back: ' + $installErr)
        }
        return @{ Installed = $touched.ToArray(); PreUpdateDir = $preDir; StagingDir = $stagingDir }
    } finally {
        if (Test-Path -LiteralPath $stagingDir) { Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $stagingParent) {
            $left = @(Get-ChildItem -LiteralPath $stagingParent -Force -ErrorAction SilentlyContinue)
            if ($left.Count -eq 0) { Remove-Item -LiteralPath $stagingParent -Force -ErrorAction SilentlyContinue }
        }
    }
}

function Get-CurrentReleaseInfo([string]$LauncherRoot) {
    $info = @{ Tag = ''; Version = ''; Commit = ''; Zip = ''; Sha256 = '' }
    $release = Join-Path $LauncherRoot 'release-info.json'
    if (Test-Path -LiteralPath $release -PathType Leaf) {
        try {
            $doc = [IO.File]::ReadAllText($release, [Text.Encoding]::UTF8) | ConvertFrom-Json
            foreach ($p in $doc.PSObject.Properties) { $info[$p.Name] = [string]$p.Value }
        } catch { }
    }
    if (-not $info.Commit) {
        $build = Join-Path $LauncherRoot 'build-info.json'
        if (Test-Path -LiteralPath $build -PathType Leaf) {
            try { $b = [IO.File]::ReadAllText($build) | ConvertFrom-Json; if ($b.PSObject.Properties.Name -contains 'commit') { $info.Commit = [string]$b.commit } } catch { }
        }
    }
    if (-not $info.Tag) { $info.Tag = 'cyberpunk-rdna2-core-12' }
    if (-not $info.Version) { $info.Version = 'Core 12' }
    return $info
}

function Get-ReleaseCoreNumber([string]$Tag) {
    if ($Tag -and $Tag -match 'core-(\d+)') { return [int]$Matches[1] }
    return 0
}

function Compare-ReleaseTags([string]$CurrentTag, [string]$LatestTag) {
    $cur = Get-ReleaseCoreNumber $CurrentTag
    $latest = Get-ReleaseCoreNumber $LatestTag
    if ($latest -gt $cur) { return 'update' }
    if ($latest -lt $cur) { return 'newer' }
    if ($LatestTag -and $LatestTag -ne $CurrentTag) { return 'different' }
    return 'current'
}

function Get-FileSha256([string]$Path) {
    return Get-PathSha256Hex $Path
}

function Get-ReleaseFileEntry($Asset) {
    if ($null -eq $Asset) { return $null }
    $name = [string](Get-ObjectProp $Asset 'name' '')
    $url = [string](Get-ObjectProp $Asset 'browser_download_url' '')
    if ([string]::IsNullOrWhiteSpace($name) -or [string]::IsNullOrWhiteSpace($url)) { return $null }
    $sha = ''
    $digest = [string](Get-ObjectProp $Asset 'digest' '')
    if ($digest) { $sha = ($digest -replace '^sha256:', '').ToLowerInvariant() }
    return @{ Name = $name; Url = $url; Size = [int64](Get-ObjectProp $Asset 'size' 0); Sha256 = $sha }
}

function Get-ReleaseFiles($Releases, $Best, [int]$BestNum) {
    $packages = New-Object System.Collections.Generic.List[object]
    $sources = New-Object System.Collections.Generic.List[object]
    $launchers = New-Object System.Collections.Generic.List[object]
    $sums = New-Object System.Collections.Generic.List[object]
    $ordered = New-Object System.Collections.Generic.List[object]
    $bestTag = ''
    if ($null -ne $Best) {
        $bestTag = [string](Get-ObjectProp $Best 'tag_name' '')
        $ordered.Add($Best)
    }
    foreach ($rel in @($Releases)) {
        if ($null -eq $rel) { continue }
        if ([bool](Get-ObjectProp $rel 'draft' $false)) { continue }
        if ($bestTag -and [string](Get-ObjectProp $rel 'tag_name' '') -eq $bestTag) { continue }
        $ordered.Add($rel)
    }
    foreach ($rel in $ordered) {
        foreach ($asset in @(Get-ObjectProp $rel 'assets' @())) {
            $name = [string](Get-ObjectProp $asset 'name' '')
            if (-not $name) { continue }
            $entry = Get-ReleaseFileEntry $asset
            if ($null -eq $entry) { continue }
            if ($name -eq 'SHA256SUMS.txt') { $sums.Add($entry); continue }
            if ($name -notmatch '\.zip$') { continue }
            if ($name -match 'source') { $sources.Add($entry) }
            elseif ($name -match 'launcher') { $launchers.Add($entry) }
            else { $packages.Add($entry) }
        }
    }
    $files = @{}
    $pkg = $null
    if ($BestNum -gt 0) {
        $candidate = @($packages | Where-Object { $_.Name -match ('core-?' + [string]$BestNum) } | Select-Object -First 1)
        if ($candidate.Count -gt 0) { $pkg = $candidate[0] }
    }
    if ($null -eq $pkg -and $packages.Count -gt 0) {
        $candidate = @($packages | Sort-Object { [int64]$_.Size } -Descending | Select-Object -First 1)
        if ($candidate.Count -gt 0) { $pkg = $candidate[0] }
    }
    if ($null -ne $pkg) { $files['Package'] = $pkg }
    if ($sources.Count -gt 0) { $files['Source'] = $sources[0] }
    if ($launchers.Count -gt 0) { $files['Launcher'] = $launchers[0] }
    if ($sums.Count -gt 0) { $files['Sums'] = $sums[0] }
    return $files
}

function Get-CurrentSettingsSummary {
    $vals = Read-IniValues $script:SettingsPath
    $keys = @('ray_tracing', 'rdna2_quality', 'upscaler', 'fsr_version', 'upscaler_mode', 'frame_generation', 'frame_generator', 'fsr_hudless', 'image_preset', 'texture_detail')
    $parts = @()
    foreach ($k in $keys) {
        $v = if ($vals.ContainsKey($k)) { [string]$vals[$k] } else { 'default' }
        $parts += ($k + '=' + $v)
    }
    return ($parts -join ' ')
}

function Get-ObjectProp($Obj, [string]$Name, $Default = $null) {
    if ($null -eq $Obj) { return $Default }
    try {
        if ($Obj -is [System.Collections.IDictionary]) {
            if ($Obj.Contains($Name)) { return $Obj[$Name] }
            return $Default
        }
        $prop = $Obj.PSObject.Properties[$Name]
        if ($null -eq $prop) { return $Default }
        return $prop.Value
    } catch { return $Default }
}

function Format-Text([string]$Template, [object[]]$Values) {
    if ($null -eq $Values -or $Values.Count -eq 0) { return $Template }
    try { return ($Template -f $Values) } catch { return $Template }
}

function Format-Inv($Value, [int]$Digits = 1) {
    if ($null -eq $Value) { return '' }
    $d = 0.0
    if ($Value -is [byte] -or $Value -is [int16] -or $Value -is [int32] -or $Value -is [int64] -or $Value -is [single] -or $Value -is [double] -or $Value -is [decimal]) {
        $d = [double]$Value
    } elseif (-not [double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) {
        if (-not [double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::CurrentCulture, [ref]$d)) { return [string]$Value }
    }
    if ($Digits -le 0) { return ([Math]::Round($d, 0)).ToString('0', [Globalization.CultureInfo]::InvariantCulture) }
    return ([Math]::Round($d, $Digits)).ToString(('0.' + ('0' * $Digits)), [Globalization.CultureInfo]::InvariantCulture)
}

function Convert-InvDouble($Value) {
    if ($null -eq $Value) { return 0.0 }
    if ($Value -is [byte] -or $Value -is [int16] -or $Value -is [int32] -or $Value -is [int64] -or $Value -is [single] -or $Value -is [double] -or $Value -is [decimal]) {
        return [double]$Value
    }
    $d = 0.0
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { return $d }
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::CurrentCulture, [ref]$d)) { return $d }
    return 0.0
}

function Format-Delta([double]$Delta, [int]$Digits = 1) {
    $sign = if ($Delta -gt 0) { '+' } else { '' }
    return $sign + (Format-Inv $Delta $Digits)
}

function Format-BenchValue($Value, [int]$Digits, [string]$Unit, [bool]$AllowZero = $false) {
    if ($null -eq $Value) { return 'N/A' }
    $d = 0.0
    if (-not [double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { return 'N/A' }
    if ($Digits -eq 0 -and $d -le 0 -and -not $AllowZero) { return 'N/A' }
    if ($Unit -and $d -le 0 -and -not $AllowZero) { return 'N/A' }
    return (Format-Inv $d $Digits) + $Unit
}

function Format-ShortDate([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return '-' }
    $text = $Value
    if ($text.Length -ge 19) { $text = $text.Substring(0, 19) }
    return $text.Replace('T', ' ')
}

function Open-FolderPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { New-Item -ItemType Directory -Force -Path $Path | Out-Null }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $Path + '"') | Out-Null
}

function Invoke-CrashScan([datetime]$Since = ([datetime]::MinValue), $ExitCode = $null) {
    $logsDir = Get-LogsDirectory $script:LocalAppData
    $crash = Find-LatestCrash $logsDir $Since
    if (-not $crash.Detected -and (Test-CrashExitCode $ExitCode)) {
        $masked = [long]$ExitCode
        if ($masked -lt 0) { $masked += 4294967296 }
        $hex = '0x' + ([uint32]($masked -band 4294967295)).ToString('X8')
        $crash = @{
            Detected = $true; LogPath = [string](Get-ObjectProp $crash 'LogPath' ''); ExitCode = [long]$ExitCode; ExitHex = $hex;
            Markers = @('process exit code ' + [string]$ExitCode + ' (' + $hex + ')'); Excerpt = @(); Dred = $false
        }
    }
    if (-not $crash.Detected) { return $null }
    $gpu = Get-GpuInfo
    $report = New-CrashReport $crash $script:StateDir $script:GameDir $script:VersionLabel (Get-CurrentSettingsSummary) $gpu.Name
    return @{ Report = $report; Crash = $crash }
}

function Get-RecoveryBackupInfo([string]$ZipPath) {
    Ensure-ZipTypes
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
        try {
            $entry = $zip.Entries | Where-Object { $_.FullName -eq 'backup.json' } | Select-Object -First 1
            if ($entry) {
                $reader = New-Object System.IO.StreamReader($entry.Open(), [Text.Encoding]::UTF8)
                try {
                    $text = $reader.ReadToEnd()
                    if ($text) { return ($text | ConvertFrom-Json) }
                } finally { $reader.Dispose() }
            }
        } finally { $zip.Dispose() }
    } catch { }
    return $null
}

function Get-AutoBackupFiles([string]$BackupDir) {
    if (-not (Test-Path -LiteralPath $BackupDir -PathType Container)) { return @() }
    return @(Get-ChildItem -LiteralPath $BackupDir -Filter 'recovery-auto-*.zip' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
}

function Remove-OldAutoBackups([string]$BackupDir, [int]$Keep = 5) {
    $files = @(Get-AutoBackupFiles $BackupDir)
    if ($files.Count -le $Keep) { return 0 }
    $removed = 0
    for ($i = $Keep; $i -lt $files.Count; $i++) {
        try {
            Remove-Item -LiteralPath $files[$i].FullName -Force -ErrorAction Stop
            $removed++
        } catch { }
    }
    return $removed
}

function Test-AutoBackupDue($LastTime, [int]$IntervalDays, [datetime]$Now) {
    if ($IntervalDays -le 0) { return $false }
    if ($null -eq $LastTime) { return $true }
    $last = [datetime]$LastTime
    return (($Now - $last).TotalDays -gt [double]$IntervalDays)
}

function Get-AutoBackupState([string]$BackupDir) {
    $files = @(Get-AutoBackupFiles $BackupDir)
    $state = @{ Count = $files.Count; LastTime = $null; LastPath = '' }
    if ($files.Count -gt 0) {
        $f = $files[0]
        $state.LastPath = [string]$f.FullName
        $t = [datetime]$f.LastWriteTime
        try {
            $info = Get-RecoveryBackupInfo $f.FullName
            if ($info) {
                $created = [string](Get-ObjectProp $info 'created' '')
                if ($created) {
                    $parsed = [datetime]::MinValue
                    if ([datetime]::TryParse($created, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind, [ref]$parsed)) { $t = $parsed }
                }
            }
        } catch { }
        $state.LastTime = $t
    }
    return $state
}

function Format-AutoBackupDays([int]$Days) {
    if ($Days -ne 1 -and $Days -ne 3 -and $Days -ne 7) { $Days = [int](Normalize-AutoBackupDays $Days) }
    return (T ('rec_auto_interval_' + [string]$Days))
}

function Get-AutoBackupIntervalDays {
    $v = 3
    if ($null -ne $script:Config -and $script:Config.ContainsKey('autoBackupDays')) { $v = [int](Normalize-AutoBackupDays $script:Config.autoBackupDays) }
    return [int]$v
}

function Format-BenchResultLabel($Result, [int]$Index) {
    $date = Format-ShortDate ([string](Get-ObjectProp $Result 'date' ''))
    $avg = Format-BenchValue (Get-ObjectProp $Result 'avg_fps' 0) 1 '' $true
    $low = Format-BenchValue (Get-ObjectProp $Result 'low1_fps' 0) 1 '' $true
    $scene = Get-BenchSceneDisplay (Get-BenchSceneKey $Result)
    return (Format-Text (T 'bench_result_line_scene') @(($Index + 1), $scene, $date, $avg, $low))
}

function Get-BenchComparisonText {
    if ($script:BenchResults.Count -lt 2) { return (T 'bench_compare_same') }
    if ($script:BenchIndexA -eq $script:BenchIndexB) { return (T 'bench_compare_same') }
    $a = $script:BenchResults[$script:BenchIndexA]
    $b = $script:BenchResults[$script:BenchIndexB]
    $lines = New-Object System.Collections.Generic.List[string]
    $sceneA = Get-BenchSceneKey $a
    $sceneB = Get-BenchSceneKey $b
    if ($sceneA -ne $sceneB) {
        $lines.Add((Format-Text (T 'bench_compare_scene_mismatch') @((Get-BenchSceneDisplay $sceneA), (Get-BenchSceneDisplay $sceneB))))
    }
    $lines.Add((T 'bench_compare_header'))
    $metrics = @(
        @{ Key = 'avg_fps'; Label = 'bench_cmp_avg'; Digits = 1; Unit = ''; AllowZero = $true },
        @{ Key = 'low1_fps'; Label = 'bench_cmp_low1'; Digits = 1; Unit = ''; AllowZero = $true },
        @{ Key = 'vram_peak_mb'; Label = 'bench_cmp_vram'; Digits = 0; Unit = ' MB'; AllowZero = $false },
        @{ Key = 'temp_peak_c'; Label = 'bench_cmp_temp'; Digits = 1; Unit = ' C'; AllowZero = $false },
        @{ Key = 'power_peak_w'; Label = 'bench_cmp_power'; Digits = 1; Unit = ' W'; AllowZero = $false }
    )
    foreach ($m in $metrics) {
        $av = Get-ObjectProp $a ([string]$m.Key) 0
        $bv = Get-ObjectProp $b ([string]$m.Key) 0
        $aText = Format-BenchValue $av ([int]$m.Digits) ([string]$m.Unit) ([bool]$m.AllowZero)
        $bText = Format-BenchValue $bv ([int]$m.Digits) ([string]$m.Unit) ([bool]$m.AllowZero)
        $deltaText = 'N/A'
        $ad = Convert-InvDouble $av
        $bd = Convert-InvDouble $bv
        $validA = ([bool]$m.AllowZero) -or ($ad -gt 0)
        $validB = ([bool]$m.AllowZero) -or ($bd -gt 0)
        if ($validA -and $validB) {
            $deltaText = Format-Delta ($bd - $ad) ([int]$m.Digits)
            if ([string]$m.Unit) { $deltaText += [string]$m.Unit }
        }
        $lines.Add((Format-Text (T 'bench_compare_line') @((T ([string]$m.Label)), $aText, $bText, $deltaText)))
    }
    return ($lines -join "`n")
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

        # cyberpunk-rdna2 start-script overlay: the scripts ship together (one script-set version) and carry the native
        # shader auto-prepare (engine prepare before the game runs, same marker after a manual prepare).
        $scriptsRoot = Join-Path $script:BuildRoot 'scripts'
        $scriptSets = @{}
        foreach ($name in @('PLAY_AMD.ps1', 'PREPARE_AMD.ps1', 'ENV_AMD.ps1', 'START_CHECKS_AMD.ps1')) {
            $file = Join-Path $scriptsRoot $name
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "scripts\$name missing" }
            $setLine = $null
            foreach ($line in @(Get-Content -LiteralPath $file -TotalCount 80)) {
                if ($line -match '^# VICTORY-SCRIPT-SET: (\S+)\s*$') { $setLine = $Matches[1]; break }
            }
            if (-not $setLine) { throw "scripts\${name}: script-set line missing" }
            $scriptSets[$name] = $setLine
        }
        if (@($scriptSets.Values | Sort-Object -Unique).Count -ne 1) { throw 'start scripts have mixed script-set versions' }
        foreach ($name in @('PLAY_AMD.ps1', 'PREPARE_AMD.ps1', 'ENV_AMD.ps1', 'START_CHECKS_AMD.ps1')) {
            $tokens = $null
            $parseErrors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $scriptsRoot $name), [ref]$tokens, [ref]$parseErrors)
            if ($parseErrors -and $parseErrors.Count -gt 0) { throw ("scripts\" + $name + " has a PowerShell syntax error: " + [string]$parseErrors[0].Message) }
        }
        $envScriptText = [IO.File]::ReadAllText((Join-Path $scriptsRoot 'ENV_AMD.ps1'), [Text.Encoding]::UTF8)
        foreach ($needle in @('function Invoke-BogdyAutoPrepare', 'function Get-BogdyPrepareFingerprint', 'function Test-BogdyPreparedCache', 'function Save-BogdyPreparedCache', "ArgumentList @('prepare')", 'auto-prepare.json', 'VICTORY_AUTO_PREPARE')) {
            if ($envScriptText -notmatch [regex]::Escape($needle)) { throw "ENV_AMD.ps1 missing auto-prepare part: $needle" }
        }
        $playScriptText = [IO.File]::ReadAllText((Join-Path $scriptsRoot 'PLAY_AMD.ps1'), [Text.Encoding]::UTF8)
        foreach ($needle in @('Invoke-BogdyAutoPrepare', '-Skip:$SkipPreparation', 'native shader preparation first')) {
            if ($playScriptText -notmatch [regex]::Escape($needle)) { throw "PLAY_AMD.ps1 missing auto-prepare part: $needle" }
        }
        $prepareScriptText = [IO.File]::ReadAllText((Join-Path $scriptsRoot 'PREPARE_AMD.ps1'), [Text.Encoding]::UTF8)
        if ($prepareScriptText -notmatch [regex]::Escape('Save-BogdyPreparedCache')) { throw 'PREPARE_AMD.ps1 does not record the prepared marker' }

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
        $backup = Update-SettingsFile $settings @{ upscaler = 'fsr'; ray_tracing = 'ps5'; motion_blur = 'off'; rdna2_quality = 'auto'; shadow_alpha_shadow_quality = 'ultra'; water_reflection_ssr = 'on' } $script:BackupDir
        if (-not $backup -or -not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'settings backup not created' }
        $vals = Read-IniValues $settings
        if ($vals['upscaler'] -ne 'fsr') { throw "settings update upscaler: $($vals['upscaler'])" }
        if ($vals['ray_tracing'] -ne 'ps5') { throw 'settings update ray_tracing' }
        if ($vals['resolution'] -ne '2560x1440') { throw 'settings update preserved row' }
        if ($vals['rdna2_quality'] -ne 'auto') { throw 'settings update rdna2_quality' }
        if ($vals['shadow_alpha_shadow_quality'] -ne 'ultra') { throw 'settings update shadow alpha' }
        if ($vals['water_reflection_ssr'] -ne 'on') { throw 'settings update water ssr' }
        $afterText = [IO.File]::ReadAllText($settings)
        if ($afterText -notmatch '# keep') { throw 'settings comments not preserved' }
        $backups = @(Get-ChildItem -LiteralPath $script:BackupDir -Filter 'settings-*.ini' -File | Sort-Object LastWriteTime -Descending)
        if ($backups.Count -lt 1) { throw 'backup list empty' }
        $safety = Restore-SettingsFile $settings $backups[0].FullName $script:BackupDir
        $restored = Read-IniValues $settings
        if ($restored['upscaler'] -ne 'xess') { throw 'restore failed' }

        foreach ($def in $script:SettingDefs) {
            if (-not $en.ContainsKey([string]$def.Label)) { throw "missing label key: $($def.Label)" }
            if (-not $en.ContainsKey([string]$def.Desc)) { throw "missing desc key: $($def.Desc)" }
            foreach ($choice in $def.Choices) {
                if ($choice -eq 'default') { continue }
                if ([string]::IsNullOrWhiteSpace($choice)) { throw "empty choice for $($def.Key)" }
            }
        }
        foreach ($key in @('adv_display', 'adv_render', 'adv_system')) {
            if (@($script:SettingDefs | Where-Object { $_.Section -eq $key }).Count -lt 1) { throw "no advanced rows for section: $key" }
        }
        foreach ($def in @($script:SettingDefs | Where-Object { $_.Section -like 'adv_*' })) {
            if ($def.Choices.Count -lt 2) { throw "advanced row needs choices: $($def.Key)" }
        }
        $seenKeys = @{}
        foreach ($def in $script:SettingDefs) {
            if ($seenKeys.ContainsKey([string]$def.Key)) { throw "duplicate setting row: $($def.Key)" }
            $seenKeys[[string]$def.Key] = $true
        }
        foreach ($key in @('rdna2_quality', 'shadow_alpha_shadow_quality', 'ped_max_texture_quality', 'water_reflection_ssr', 'water_reflection_res_x', 'tex_lod_scale_buildings', 'texture_streaming_quality', 'imposter_quality', 'resolution', 'fps_mode', 'texture_preset', 'vram_target', 'color_grade')) {
            if (-not $seenKeys.ContainsKey($key)) { throw "missing setting row: $key" }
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

        foreach ($k in @('nav_benchmark', 'bench_title', 'bench_start', 'bench_rec_prefix', 'bench_reason_ps5', 'rec_backup_title', 'rec_scan', 'rec_rollback', 'upd_check', 'upd_download', 'bench_scene_label', 'bench_runs_label', 'bench_batch_format', 'bench_compare_scene_mismatch', 'upd_install', 'rec_auto_title', 'rec_auto_info', 'rec_auto_interval_3', 'rdna2_quality', 'desc_rdna2_quality', 'upd_files_title', 'upd_download_source', 'upd_download_launcher', 'upd_download_sums', 'upd_file_package', 'upd_file_source', 'upd_file_launcher', 'upd_file_sums', 'upd_file_line', 'upd_file_missing', 'log_release_file_verified', 'log_release_file_downloaded', 'status_shaders_preparing', 'status_shaders_ready', 'status_shaders_failed')) {
            if (-not $en.ContainsKey($k)) { throw "missing ui key: $k" }
        }

        Add-Type -AssemblyName PresentationFramework
        Add-Type -AssemblyName PresentationCore
        Add-Type -AssemblyName WindowsBase
        $selfScript = Join-Path $PSScriptRoot 'cyberpunk-rdna2-launcher.ps1'
        if (-not (Test-Path -LiteralPath $selfScript -PathType Leaf)) { throw 'launcher source file missing for xaml check' }
        $selfSource = [IO.File]::ReadAllText($selfScript, [Text.Encoding]::UTF8)
        $xamlMatch = [regex]::Match($selfSource, "(?s)\`$xaml = @'\r?\n(.*?)\r?\n'@")
        if (-not $xamlMatch.Success) { throw 'launcher xaml block missing' }
        $parsedWindow = $null
        try { $parsedWindow = [Windows.Markup.XamlReader]::Parse($xamlMatch.Groups[1].Value) }
        catch { throw ('launcher xaml parse failed: ' + $_.Exception.Message) }
        if (-not $parsedWindow) { throw 'launcher xaml parsed to nothing' }
        foreach ($uiName in @('QualityRows', 'UpscaleRows', 'UpdDownloadLauncherBtn', 'UpdFilesText', 'LogBox', 'AdvancedPanel', 'NavAdvancedBtn', 'AdvRows', 'AdvFilterBox', 'AdvCategoryList', 'MaxBtn')) {
            if (-not $parsedWindow.FindName($uiName)) { throw "launcher xaml missing control: $uiName" }
        }
        $parsedStyle = $parsedWindow.FindResource('NeonButton')
        if (-not $parsedStyle) { throw 'launcher xaml missing NeonButton style' }
        foreach ($key in @('adv_display', 'adv_render', 'adv_system')) {
            if (@($script:SettingDefs | Where-Object { $_.Section -eq $key }).Count -lt 1) { throw "no advanced rows for section: $key" }
        }
        foreach ($def in @($script:SettingDefs | Where-Object { $_.Section -like 'adv_*' })) {
            if ($def.Choices.Count -lt 2) { throw "advanced row needs choices: $($def.Key)" }
        }
        foreach ($labelKey in @('advanced_title', 'advanced_intro', 'advanced_filter', 'advanced_filter_clear', 'adv_cat_display', 'adv_cat_render', 'adv_cat_system', 'advanced_count_format', 'maximize')) {
            if (-not $en.ContainsKey($labelKey)) { throw "missing advanced ui key: $labelKey" }
        }

        Ensure-ZipTypes
        $benchCsv = Join-Path $tempBase 'bench.frames.csv'
        $csvLines = New-Object System.Collections.Generic.List[string]
        $csvLines.Add('frame,t_us,frame_ms,fg,in_world')
        for ($i = 0; $i -lt 5; $i++) {
            $csvLines.Add(('pre-{0},{1},5.0,0,0' -f $i, ($i * 10000)))
        }
        for ($i = 0; $i -lt 100; $i++) {
            $ms = if ($i -eq 99) { '50.0' } else { '10.0' }
            $fg = if ($i % 2 -eq 0) { '1' } else { '0' }
            $csvLines.Add(('{0},{1},{2},{3},1' -f $i, (1000000 + $i * 10000), $ms, $fg))
        }
        [IO.File]::WriteAllText($benchCsv, (($csvLines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
        $stats = Get-CsvBenchmarkStats $benchCsv 1.0 $true
        if (-not $stats) { throw 'benchmark stats not computed' }
        if ($stats.Frames -ne 100) { throw "benchmark frame count: $($stats.Frames)" }
        if ([Math]::Abs([double]$stats.AvgFps - 96.15) -gt 0.05) { throw "benchmark avg fps: $($stats.AvgFps)" }
        if ([Math]::Abs([double]$stats.Low1Fps - 20.0) -gt 0.01) { throw "benchmark 1% low: $($stats.Low1Fps)" }
        if ([Math]::Abs([double]$stats.FgShare - 0.5) -gt 0.001) { throw "benchmark fg share: $($stats.FgShare)" }
        $shortStats = Get-CsvBenchmarkStats $benchCsv 0.5 $true
        if (-not $shortStats -or $shortStats.Frames -ne 51) { throw 'benchmark duration window failed' }
        $noWorldCsv = Join-Path $tempBase 'bench-noworld.frames.csv'
        [IO.File]::WriteAllText($noWorldCsv, "frame,t_us,frame_ms,fg,in_world`r`n0,0,10.0,0,0`r`n1,10000,10.0,0,0`r`n", [Text.Encoding]::ASCII)
        if ($null -ne (Get-CsvBenchmarkStats $noWorldCsv 0 $true)) { throw 'benchmark world filter failed' }
        if (-not (Get-CsvBenchmarkStats $noWorldCsv 0 $false)) { throw 'benchmark optional world filter failed' }
        if ($null -ne (Get-CsvBenchmarkStats (Join-Path $tempBase 'missing.frames.csv') 0 $true)) { throw 'benchmark missing csv failed' }

        $rec = Get-PresetRecommendation ([pscustomobject]@{ AvgFps = 120; Low1Fps = 90 }) 8000 70 16000
        if ($rec.Preset -ne 'ps5-pro') { throw "recommendation ps5-pro: $($rec.Preset)" }
        $rec = Get-PresetRecommendation ([pscustomobject]@{ AvgFps = 120; Low1Fps = 90 }) 0 85 16000
        if ($rec.Preset -ne 'series-s') { throw "recommendation thermal: $($rec.Preset)" }
        $rec = Get-PresetRecommendation ([pscustomobject]@{ AvgFps = 120; Low1Fps = 90 }) 14500 70 16000
        if ($rec.Preset -ne 'series-s') { throw "recommendation vram: $($rec.Preset)" }
        $rec = Get-PresetRecommendation ([pscustomobject]@{ AvgFps = 70; Low1Fps = 55 }) 6000 72 16000
        if ($rec.Preset -ne 'ps5') { throw "recommendation ps5: $($rec.Preset)" }
        $rec = Get-PresetRecommendation ([pscustomobject]@{ AvgFps = 50; Low1Fps = 45 }) 6000 72 16000
        if ($rec.Preset -ne 'series-s') { throw "recommendation low fps: $($rec.Preset)" }

        Save-BenchResults $script:StateDir @([ordered]@{ id = 'selftest'; date = (Get-Date).ToString('o'); avg_fps = 100.0; low1_fps = 80.0 })
        $loaded = @(Load-BenchResults $script:StateDir)
        if ($loaded.Count -ne 1 -or [double](Get-ObjectProp $loaded[0] 'avg_fps' 0) -ne 100.0) { throw 'benchmark results save/load failed' }

        $sceneA = [pscustomobject]@{ scene = 'city'; date = '2026-01-01T10:00:00'; avg_fps = 100.0; low1_fps = 80.0; min_fps = 60.0; p99_ms = 12.0; vram_peak_mb = 8000.0; temp_peak_c = 70.0; power_peak_w = 200.0 }
        $sceneB = [pscustomobject]@{ scene = 'driving'; date = '2026-01-01T10:01:00'; avg_fps = 90.0; low1_fps = 75.0; vram_peak_mb = 8100.0; temp_peak_c = 71.0; power_peak_w = 205.0 }
        $sceneC = [pscustomobject]@{ scene = 'city'; date = '2026-01-01T10:02:00'; avg_fps = 110.0; low1_fps = 85.0; vram_peak_mb = 8200.0; temp_peak_c = 72.0; power_peak_w = 210.0 }
        $sceneD = [pscustomobject]@{ date = '2026-01-01T10:03:00'; avg_fps = 95.0; low1_fps = 70.0; vram_peak_mb = 7900.0; temp_peak_c = 69.0; power_peak_w = 195.0 }
        $sceneResults = @($sceneA, $sceneB, $sceneC, $sceneD)
        if ((Get-BenchSceneKey $sceneA) -ne 'city') { throw 'scene key city' }
        if ((Get-BenchSceneKey $sceneD) -ne 'unlabeled') { throw 'scene key legacy' }
        if ((Get-BenchSceneDisplay 'driving') -ne (T 'bench_scene_driving')) { throw 'scene display' }
        if ((Get-BenchSceneNeighborIndex $sceneResults 0 'city' 1 0) -ne 2) { throw 'scene neighbor forward' }
        if ((Get-BenchSceneNeighborIndex $sceneResults 2 'city' -1 -1) -ne 0) { throw 'scene neighbor backward' }
        if ((Get-BenchSceneNeighborIndex $sceneResults 0 'unlabeled' 1 -1) -ne 3) { throw 'scene neighbor legacy' }
        if ((Get-BenchSceneNeighborIndex $sceneResults 0 'nope' 1 -1) -ne -1) { throw 'scene neighbor none' }
        if ((Get-BenchSceneNeighborIndex @() 0 'city' 1 -1) -ne -1) { throw 'scene neighbor empty' }
        $initIdx = Get-BenchInitialIndices $sceneResults
        if ([int]$initIdx.A -ne 3 -or [int]$initIdx.B -ne 2) { throw 'initial indices fallback' }
        $initSame = Get-BenchInitialIndices @($sceneA, $sceneB, $sceneC)
        if ([int]$initSame.A -ne 2 -or [int]$initSame.B -ne 0) { throw 'initial indices same label' }
        $initDiff = Get-BenchInitialIndices @($sceneA, $sceneB)
        if ([int]$initDiff.A -ne 1 -or [int]$initDiff.B -ne 0) { throw 'initial indices different label' }

        $script:BenchResults = @($sceneA, $sceneB)
        $script:BenchIndexA = 0
        $script:BenchIndexB = 1
        $cmpDiff = Get-BenchComparisonText
        $mismatchTemplate = T 'bench_compare_scene_mismatch'
        $mismatchPrefix = $mismatchTemplate
        if ($mismatchTemplate.Contains('{')) { $mismatchPrefix = $mismatchTemplate.Substring(0, $mismatchTemplate.IndexOf('{')).Trim() }
        if (-not $mismatchPrefix) { throw 'comparison mismatch template missing' }
        if ($cmpDiff -notmatch [regex]::Escape($mismatchPrefix)) { throw 'comparison scene warning missing' }
        $script:BenchResults = @($sceneA, $sceneC)
        $script:BenchIndexB = 1
        $cmpSame = Get-BenchComparisonText
        if ($cmpSame -match [regex]::Escape($mismatchPrefix)) { throw 'comparison same scene warned' }
        if ($cmpSame -notmatch [regex]::Escape((T 'bench_compare_header'))) { throw 'comparison header missing' }
        if ((Format-BenchResultLabel $sceneA 0) -notmatch [regex]::Escape((T 'bench_scene_city'))) { throw 'result label scene missing' }

        $batchRuns = @(
            [pscustomobject]@{ avg_fps = 100.0; low1_fps = 70.0; vram_peak_mb = 8000.0; temp_peak_c = 70.0; power_peak_w = 200.0 },
            [pscustomobject]@{ avg_fps = 90.0; low1_fps = 65.0; vram_peak_mb = 8500.0; temp_peak_c = 72.0; power_peak_w = 220.0 },
            [pscustomobject]@{ avg_fps = 110.0; low1_fps = 75.0; vram_peak_mb = 8200.0; temp_peak_c = 74.0; power_peak_w = 210.0 }
        )
        $batch = Get-BenchBatchSummary $batchRuns 'city' 'selftest-batch' 60.0
        if (-not $batch) { throw 'batch summary not computed' }
        if ([int](Get-ObjectProp $batch 'runs' 0) -ne 3) { throw 'batch summary runs' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'avg_fps' 0) - 100.0) -gt 0.01) { throw 'batch summary avg fps' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'low1_fps' 0) - 70.0) -gt 0.01) { throw 'batch summary avg low' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'worst_low1_fps' 0) - 65.0) -gt 0.01) { throw 'batch summary worst low' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'vram_peak_mb' 0) - 8500.0) -gt 0.01) { throw 'batch summary vram' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'temp_peak_c' 0) - 74.0) -gt 0.01) { throw 'batch summary temp' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'avg_fps_spread' 0) - 20.0) -gt 0.01) { throw 'batch summary spread' }
        if ([Math]::Abs([double](Get-ObjectProp $batch 'consistency_score' 0) - 80.0) -gt 0.01) { throw 'batch summary consistency' }
        $singleBatch = Get-BenchBatchSummary @($batchRuns[0]) 'city' 'one' 60.0
        if ([Math]::Abs([double](Get-ObjectProp $singleBatch 'consistency_score' 0) - 100.0) -gt 0.01) { throw 'single run consistency' }
        $batchText = Format-BenchBatchSummary $batch
        if (($batchText -notmatch '80\.0') -or ($batchText -notmatch [regex]::Escape((T 'bench_scene_city')))) { throw 'batch summary format' }
        Save-BenchBatch $script:StateDir $batch
        $savedBatches = @(Load-BenchBatches $script:StateDir)
        if ($savedBatches.Count -ne 1 -or [int](Get-ObjectProp $savedBatches[0] 'runs' 0) -ne 3) { throw 'batch save/load failed' }
        Save-BenchResults $script:StateDir @([ordered]@{ id = 'selftest2'; date = (Get-Date).ToString('o'); scene = 'driving'; avg_fps = 90.0; low1_fps = 70.0 })
        $afterSave = @(Load-BenchResults $script:StateDir)
        if ($afterSave.Count -ne 1 -or (Get-ObjectProp $afterSave[0] 'id' '') -ne 'selftest2') { throw 'batch-preserving result save failed' }
        if (@(Load-BenchBatches $script:StateDir).Count -ne 1) { throw 'batch lost after result save' }

        if ((Compare-ReleaseTags 'cyberpunk-rdna2-core-11' 'cyberpunk-rdna2-core-12') -ne 'update') { throw 'release compare update' }
        if ((Compare-ReleaseTags 'cyberpunk-rdna2-core-11' 'cyberpunk-rdna2-core-11') -ne 'current') { throw 'release compare current' }
        if ((Compare-ReleaseTags 'cyberpunk-rdna2-core-11' 'cyberpunk-rdna2-core-10') -ne 'newer') { throw 'release compare newer' }
        if ((Compare-ReleaseTags 'cyberpunk-rdna2-core-11' 'cyberpunk-rdna2-core-11-hotfix') -ne 'different') { throw 'release compare different' }
        $riFallback = Get-CurrentReleaseInfo $tempBase
        if ($riFallback.Tag -ne 'cyberpunk-rdna2-core-12' -or $riFallback.Version -ne 'Core 12') { throw 'release info fallback' }
        [IO.File]::WriteAllText((Join-Path $tempBase 'release-info.json'), '{"tag":"cyberpunk-rdna2-core-11","version":"Core 11","commit":"deadbeef"}', [Text.Encoding]::UTF8)
        $ri = Get-CurrentReleaseInfo $tempBase
        if ($ri.Tag -ne 'cyberpunk-rdna2-core-11' -or $ri.Commit -ne 'deadbeef') { throw 'release info file read' }

        $fakeBest = [pscustomobject]@{ tag_name = 'cyberpunk-rdna2-core-11'; draft = $false; assets = @(
            [pscustomobject]@{ name = 'cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core11.zip'; browser_download_url = 'https://example.invalid/pkg.zip'; size = 168000; digest = 'sha256:AABB' },
            [pscustomobject]@{ name = 'cyberpunk-rdna2-launcher-standalone-core11.zip'; browser_download_url = 'https://example.invalid/launcher.zip'; size = 4000; digest = 'sha256:CCDD' },
            [pscustomobject]@{ name = 'cyberpunk-rdna2-source-v3.1.1-core11.zip'; browser_download_url = 'https://example.invalid/src.zip'; size = 19000; digest = 'sha256:EEFF' },
            [pscustomobject]@{ name = 'SHA256SUMS.txt'; browser_download_url = 'https://example.invalid/SHA256SUMS.txt'; size = 300; digest = '' }
        ) }
        $fakeOld = [pscustomobject]@{ tag_name = 'cyberpunk-rdna2-core-10'; draft = $false; assets = @(
            [pscustomobject]@{ name = 'cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core10.zip'; browser_download_url = 'https://example.invalid/pkg10.zip'; size = 160000; digest = 'sha256:1234' }
        ) }
        $fakeStandalone = [pscustomobject]@{ tag_name = 'cyberpunk-rdna2-launcher-standalone'; draft = $false; assets = @(
            [pscustomobject]@{ name = 'cyberpunk-rdna2-launcher-only-core11.zip'; browser_download_url = 'https://example.invalid/launcher-only.zip'; size = 4000; digest = 'sha256:CCDD' }
        ) }
        $rf = Get-ReleaseFiles @($fakeBest, $fakeStandalone) $fakeBest 11
        if ($rf['Package'].Name -ne 'cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core11.zip' -or $rf['Package'].Sha256 -ne 'aabb') { throw 'release files package' }
        if ($rf['Source'].Name -notmatch 'source' -or $rf['Launcher'].Name -notmatch 'launcher' -or $rf['Sums'].Name -ne 'SHA256SUMS.txt') { throw 'release files source/launcher/sums' }
        $rf2 = Get-ReleaseFiles @($fakeStandalone, $fakeOld) $fakeStandalone 0
        if (-not $rf2.ContainsKey('Package') -or $rf2['Package'].Name -notmatch 'core10') { throw 'release files fallback package' }
        if (-not $rf2.ContainsKey('Launcher') -or $rf2['Launcher'].Name -notmatch 'launcher') { throw 'release files fallback launcher' }

        $crashLogs = Get-LogsDirectory $script:LocalAppData
        New-Item -ItemType Directory -Force -Path $crashLogs | Out-Null
        $crashLog = Join-Path $crashLogs '20260101-120000-runtime.log'
        [IO.File]::WriteAllText($crashLog, "boot ok`nDXGI_ERROR_DEVICE_REMOVED 0x887A0005`nDRED PageFault at 0x1234`n", [Text.Encoding]::UTF8)
        [IO.File]::WriteAllText($crashLog + '.exit.json', '{"ExitCode": -2005270523, "ExitCodeHex": "0x887A0005"}', [Text.Encoding]::UTF8)
        $crash = Find-LatestCrash $crashLogs
        if (-not $crash.Detected -or -not $crash.Dred) { throw 'crash marker detection failed' }
        $report = New-CrashReport $crash $script:StateDir 'C:\game' 'Core 8' 'upscaler=fsr' 'RX 6800 XT'
        if (-not $report -or -not (Test-Path -LiteralPath $report -PathType Leaf)) { throw 'crash report not created' }
        if (-not (Test-Path -LiteralPath ([IO.Path]::ChangeExtension($report, '.json')) -PathType Leaf)) { throw 'crash report json not created' }
        $cleanLogs = Join-Path $tempBase 'logs-clean'
        New-Item -ItemType Directory -Force -Path $cleanLogs | Out-Null
        $cleanLog = Join-Path $cleanLogs '20260101-130000-runtime.log'
        [IO.File]::WriteAllText($cleanLog, "all good`n", [Text.Encoding]::UTF8)
        [IO.File]::WriteAllText($cleanLog + '.exit.json', '{"ExitCode": 0, "ExitCodeHex": "0x00000000"}', [Text.Encoding]::UTF8)
        if ((Find-LatestCrash $cleanLogs).Detected) { throw 'clean log treated as crash' }
        if (-not (Test-CrashExitCode 5) -or (Test-CrashExitCode 0) -or (Test-CrashExitCode 3221225786)) { throw 'crash exit code filter failed' }

        $beforeRecoveryText = [IO.File]::ReadAllText($settings)
        $cacheDir = Get-CacheDirectory $script:LocalAppData
        $cacheShaders = Join-Path $cacheDir 'shaders'
        New-Item -ItemType Directory -Force -Path $cacheShaders | Out-Null
        $cacheMarker = Join-Path $cacheShaders 'cache-test.bin'
        [IO.File]::WriteAllText($cacheMarker, 'cachedata', [Text.Encoding]::ASCII)
        $recBackupDir = Join-Path $script:StateDir 'recovery\backups'
        $recBackup = New-RecoveryBackup (Get-DataDirectory $script:LocalAppData) $cacheDir $recBackupDir 'Core 8'
        if (-not (Test-Path -LiteralPath $recBackup.Path -PathType Leaf)) { throw 'recovery backup not created' }
        if ($recBackup.DataFiles -lt 1 -or $recBackup.CacheFiles -lt 1) { throw 'recovery backup empty' }
        $bkInfo = Get-RecoveryBackupInfo $recBackup.Path
        if (-not $bkInfo -or (Get-ObjectProp $bkInfo 'version' '') -ne 'Core 8') { throw 'recovery backup manifest missing' }
        [IO.File]::WriteAllText($settings, "[picture]`r`nupscaler = corrupt`r`n", [Text.Encoding]::UTF8)
        Remove-Item -LiteralPath $cacheMarker -Force
        $restoreResult = Restore-RecoveryBackup $recBackup.Path (Get-DataDirectory $script:LocalAppData) $cacheDir
        if ((Get-ObjectProp $restoreResult 'Restored' 0) -lt 2) { throw 'recovery restore count' }
        if ([IO.File]::ReadAllText($settings) -ne $beforeRecoveryText) { throw 'recovery restore settings' }
        if ([IO.File]::ReadAllText($cacheMarker) -ne 'cachedata') { throw 'recovery restore cache' }
        $preRestore = @(Get-ChildItem -LiteralPath (Join-Path $script:LocalAppData 'VIctoryBogdy') -Directory -Filter '*.before-restore-*')
        if ($preRestore.Count -lt 1) { throw 'recovery pre-restore copy missing' }

        $fakeRoot = Join-Path $tempBase 'rollback-root'
        New-Item -ItemType Directory -Force -Path (Join-Path $fakeRoot 'scripts'), (Join-Path $fakeRoot 'launcher'), (Join-Path $fakeRoot 'mods\BogdyMenu\themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'victory-amd.exe'), 'exe-v1', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'build-info.json'), '{"commit":"selftest"}', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'scripts\PLAY_AMD.ps1'), 'script-v1', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'launcher\cyberpunk-rdna2-launcher.ps1'), 'launcher-v1', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini'), 'theme-v1', [Text.Encoding]::ASCII)
        $healthyManifest = Save-HealthySnapshot $fakeRoot $script:StateDir 'Core 8'
        if ((Get-ObjectProp $healthyManifest 'copied' 0) -lt 4) { throw 'healthy snapshot copy count' }
        if (-not (Get-HealthyInfo $script:StateDir)) { throw 'healthy snapshot manifest missing' }
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'victory-amd.exe'), 'exe-broken', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'scripts\PLAY_AMD.ps1'), 'script-broken', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'launcher\cyberpunk-rdna2-launcher.ps1'), 'launcher-broken', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini'), 'theme-broken', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $fakeRoot 'mods\BogdyMenu\other.ini'), 'keep-me', [Text.Encoding]::ASCII)
        $preRollback = Restore-HealthySnapshot $fakeRoot $script:StateDir
        if ([IO.File]::ReadAllText((Join-Path $fakeRoot 'victory-amd.exe')) -ne 'exe-v1') { throw 'healthy rollback exe' }
        if ([IO.File]::ReadAllText((Join-Path $fakeRoot 'scripts\PLAY_AMD.ps1')) -ne 'script-v1') { throw 'healthy rollback script' }
        if ([IO.File]::ReadAllText((Join-Path $fakeRoot 'launcher\cyberpunk-rdna2-launcher.ps1')) -ne 'launcher-v1') { throw 'healthy rollback launcher' }
        if ([IO.File]::ReadAllText((Join-Path $fakeRoot 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini')) -ne 'theme-v1') { throw 'healthy rollback theme' }
        if ([IO.File]::ReadAllText((Join-Path $fakeRoot 'mods\BogdyMenu\other.ini')) -ne 'keep-me') { throw 'healthy rollback removed unrelated mod' }
        if (-not (Test-Path -LiteralPath (Join-Path $preRollback 'victory-amd.exe') -PathType Leaf)) { throw 'pre-rollback copy missing' }

        $updRoot = Join-Path $tempBase 'update-root'
        $updState = Join-Path $tempBase 'update-state'
        New-Item -ItemType Directory -Force -Path (Join-Path $updRoot 'scripts'), (Join-Path $updRoot 'launcher'), (Join-Path $updRoot 'mods\BogdyMenu\themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $updRoot 'victory-amd.exe'), 'old-exe', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'build-info.json'), '{"commit":"old"}', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'release-info.json'), '{"tag":"cyberpunk-rdna2-core-7","version":"Core 7"}', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'cyberpunk-rdna2-launcher.ps1'), 'old-root-launcher', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'scripts\PLAY_AMD.ps1'), 'old-script', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'launcher\cyberpunk-rdna2-launcher.ps1'), 'old-launcher', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini'), 'old-theme', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'mods\BogdyMenu\other.ini'), 'keep-mod', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $updRoot 'user-save.txt'), 'keep-save', [Text.Encoding]::ASCII)
        $null = Save-HealthySnapshot $updRoot $updState 'Core 7'
        $pkgSrc = Join-Path $tempBase 'update-pkg-src'
        New-Item -ItemType Directory -Force -Path (Join-Path $pkgSrc 'scripts'), (Join-Path $pkgSrc 'launcher'), (Join-Path $pkgSrc 'mods\BogdyMenu\themes') | Out-Null
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'victory-amd.exe'), 'new-exe', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'build-info.json'), '{"commit":"new"}', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'release-info.json'), '{"tag":"cyberpunk-rdna2-core-8","version":"Core 8"}', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'cyberpunk-rdna2-launcher.ps1'), 'new-root-launcher', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'scripts\PLAY_AMD.ps1'), 'new-script', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'scripts\NEW_SCRIPT.ps1'), 'new-extra-script', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'launcher\cyberpunk-rdna2-launcher.ps1'), 'new-launcher', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $pkgSrc 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini'), 'new-theme', [Text.Encoding]::ASCII)
        $badPkgSrc = Join-Path $tempBase 'update-bad-src'
        New-Item -ItemType Directory -Force -Path $badPkgSrc | Out-Null
        [IO.File]::WriteAllText((Join-Path $badPkgSrc 'victory-amd.exe'), 'x', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $badPkgSrc 'build-info.json'), '{}', [Text.Encoding]::ASCII)
        if (Test-UpdateStagingRoot $badPkgSrc) { throw 'staging validation accepted missing launcher' }
        $updZip = Join-Path $tempBase 'update-package.zip'
        [IO.Compression.ZipFile]::CreateFromDirectory($pkgSrc, $updZip)
        $probeStage = Join-Path $tempBase 'probe-stage'
        if (-not (Test-UpdateStagingRoot (Expand-UpdateStagingZip $updZip $probeStage))) { throw 'staging validation rejected valid package' }
        $updZipSha = Get-FileSha256 $updZip
        $updInstall = Install-UpdateFromZip $updZip $updRoot $updState 'Core 7' 'cyberpunk-rdna2-core-8' $updZipSha
        if (@($updInstall.Installed).Count -lt 4) { throw 'update install count' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'victory-amd.exe')) -ne 'new-exe') { throw 'update install exe' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'build-info.json')) -ne '{"commit":"new"}') { throw 'update install build-info' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'release-info.json')) -ne '{"tag":"cyberpunk-rdna2-core-8","version":"Core 8"}') { throw 'update install release-info' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'cyberpunk-rdna2-launcher.ps1')) -ne 'new-root-launcher') { throw 'update install launcher script' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'scripts\PLAY_AMD.ps1')) -ne 'new-script') { throw 'update install scripts' }
        if (-not (Test-Path -LiteralPath (Join-Path $updRoot 'scripts\NEW_SCRIPT.ps1') -PathType Leaf)) { throw 'update install new script' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'launcher\cyberpunk-rdna2-launcher.ps1')) -ne 'new-launcher') { throw 'update install launcher dir' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'mods\BogdyMenu\themes\cyberpunk-rdna2.ini')) -ne 'new-theme') { throw 'update install theme' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'mods\BogdyMenu\other.ini')) -ne 'keep-mod') { throw 'update install touched unrelated mod' }
        if ([IO.File]::ReadAllText((Join-Path $updRoot 'user-save.txt')) -ne 'keep-save') { throw 'update install touched save' }
        if ([IO.File]::ReadAllText((Join-Path $updInstall.PreUpdateDir 'victory-amd.exe')) -ne 'old-exe') { throw 'pre-update backup exe' }
        if ([IO.File]::ReadAllText((Join-Path $updInstall.PreUpdateDir 'scripts\PLAY_AMD.ps1')) -ne 'old-script') { throw 'pre-update backup script' }
        $updHealthy = Get-HealthyInfo $updState
        if (-not $updHealthy -or (Get-ObjectProp $updHealthy 'version' '') -ne 'Core 7') { throw 'update healthy snapshot not refreshed' }
        if ([IO.File]::ReadAllText((Join-Path $updState 'healthy\files\victory-amd.exe')) -ne 'old-exe') { throw 'updated healthy snapshot content' }
        if (@(Get-ChildItem -LiteralPath (Join-Path $updState 'recovery') -Directory -Filter 'healthy-old-*' -ErrorAction SilentlyContinue).Count -lt 1) { throw 'old healthy snapshot not kept' }
        if (Test-Path -LiteralPath ([string]$updInstall.StagingDir)) { throw 'staging not cleaned after install' }
        if (-not (Compare-PathHash (Join-Path $pkgSrc 'victory-amd.exe') (Join-Path $updRoot 'victory-amd.exe'))) { throw 'hash compare equal' }
        if (Compare-PathHash (Join-Path $pkgSrc 'victory-amd.exe') (Join-Path $updRoot 'build-info.json')) { throw 'hash compare different' }
        $shaFailed = $false
        try { $null = Install-UpdateFromZip $updZip $updRoot $updState 'Core 8' 'cyberpunk-rdna2-core-8' ('0' * 64) } catch { $shaFailed = $true }
        if (-not $shaFailed) { throw 'update sha mismatch not rejected' }
        $tagFailed = $false
        try { $null = Install-UpdateFromZip $updZip $updRoot $updState 'Core 8' 'cyberpunk-rdna2-core-99' $updZipSha } catch { $tagFailed = $true }
        if (-not $tagFailed) { throw 'update tag mismatch not rejected' }
        $unsafeZip = Join-Path $tempBase 'unsafe-update.zip'
        Ensure-ZipTypes
        $uz = [IO.Compression.ZipFile]::Open($unsafeZip, [IO.Compression.ZipArchiveMode]::Create)
        try {
            $entry = $uz.CreateEntry('../evil.txt')
            $writer = New-Object System.IO.StreamWriter($entry.Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write('evil') } finally { $writer.Dispose() }
        } finally { $uz.Dispose() }
        $unsafeBlocked = $false
        try { $null = Expand-UpdateStagingZip $unsafeZip (Join-Path $tempBase 'unsafe-stage') } catch { $unsafeBlocked = $true }
        if (-not $unsafeBlocked) { throw 'unsafe zip entry accepted' }
        $bootRoot = Join-Path $tempBase 'bootstrap-root'
        $bootState = Join-Path $tempBase 'bootstrap-state'
        New-Item -ItemType Directory -Force -Path $bootRoot | Out-Null
        $bootInstall = Install-UpdateFromZip $updZip $bootRoot $bootState 'Core 11' 'cyberpunk-rdna2-core-8' $updZipSha
        if (@($bootInstall.Installed).Count -lt 4) { throw 'bootstrap install count' }
        if ([IO.File]::ReadAllText((Join-Path $bootRoot 'victory-amd.exe')) -ne 'new-exe') { throw 'bootstrap install exe' }
        if (-not (Test-Path -LiteralPath (Join-Path $bootRoot 'cyberpunk-rdna2-launcher.ps1') -PathType Leaf)) { throw 'bootstrap install launcher' }
        if (-not (Test-Path -LiteralPath $bootInstall.PreUpdateDir -PathType Container)) { throw 'bootstrap pre-update dir' }
        $rbRoot = Join-Path $tempBase 'update-rollback-root'
        New-Item -ItemType Directory -Force -Path (Join-Path $rbRoot 'scripts') | Out-Null
        [IO.File]::WriteAllText((Join-Path $rbRoot 'victory-amd.exe'), 'old2-exe', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $rbRoot 'scripts\PLAY_AMD.ps1'), 'old2-script', [Text.Encoding]::ASCII)
        [IO.File]::WriteAllText((Join-Path $rbRoot 'mods'), 'mods-is-a-file', [Text.Encoding]::ASCII)
        $rbState = Join-Path $tempBase 'update-rollback-state'
        $rbFailed = $false
        $rbErr = ''
        try { $null = Install-UpdateFromZip $updZip $rbRoot $rbState 'Core 7' 'cyberpunk-rdna2-core-8' $updZipSha } catch { $rbFailed = $true; $rbErr = $_.Exception.Message }
        if (-not $rbFailed) { throw 'update replacement failure not triggered' }
        if ($rbErr -notmatch 'rolled back') { throw ('update rollback message missing: ' + $rbErr) }
        if ([IO.File]::ReadAllText((Join-Path $rbRoot 'victory-amd.exe')) -ne 'old2-exe') { throw 'update rollback exe' }
        if ([IO.File]::ReadAllText((Join-Path $rbRoot 'scripts\PLAY_AMD.ps1')) -ne 'old2-script') { throw 'update rollback scripts' }
        if ([IO.File]::ReadAllText((Join-Path $rbRoot 'mods')) -ne 'mods-is-a-file') { throw 'update rollback altered unrelated file' }
        if (Test-Path -LiteralPath (Join-Path $rbRoot 'launcher')) { throw 'update rollback left new launcher dir' }
        if (Test-Path -LiteralPath (Join-Path $rbRoot 'release-info.json')) { throw 'update rollback left new release-info' }

        if ((Normalize-AutoBackupDays '1') -ne 1 -or (Normalize-AutoBackupDays '7') -ne 7 -or (Normalize-AutoBackupDays '5') -ne 3 -or (Normalize-AutoBackupDays 'bad') -ne 3) { throw 'auto backup days normalization' }
        $cfgDefault = Read-LauncherConfig
        if ([int]$cfgDefault.autoBackupDays -ne 3) { throw 'auto backup default config' }
        $cfgDefault.language = 'en'
        $cfgDefault.gameDir = 'C:\GameTest'
        $cfgDefault.autoBackupDays = 7
        Write-LauncherConfig $cfgDefault
        $cfgRead = Read-LauncherConfig
        if ([int]$cfgRead.autoBackupDays -ne 7 -or [string]$cfgRead.gameDir -ne 'C:\GameTest' -or [string]$cfgRead.language -ne 'en') { throw 'auto backup config persistence' }
        $script:Config = @{ language = 'en'; gameDir = ''; autoBackupDays = 3 }
        if ((Get-AutoBackupIntervalDays) -ne 3) { throw 'auto backup interval 3' }
        $script:Config.autoBackupDays = 1
        if ((Get-AutoBackupIntervalDays) -ne 1) { throw 'auto backup interval 1' }
        $script:Config.autoBackupDays = 5
        if ((Get-AutoBackupIntervalDays) -ne 3) { throw 'auto backup interval invalid' }
        if ((Format-AutoBackupDays 7) -ne (T 'rec_auto_interval_7')) { throw 'auto backup interval display' }
        $dueNow = Get-Date
        if (-not (Test-AutoBackupDue $null 1 $dueNow)) { throw 'auto backup due when never run' }
        if (Test-AutoBackupDue ($dueNow.AddHours(-20)) 1 $dueNow) { throw 'auto backup due too early 1d' }
        if (-not (Test-AutoBackupDue ($dueNow.AddHours(-25)) 1 $dueNow)) { throw 'auto backup not due after 1d' }
        if (Test-AutoBackupDue ($dueNow.AddDays(-2)) 3 $dueNow) { throw 'auto backup due too early 3d' }
        if (-not (Test-AutoBackupDue ($dueNow.AddDays(-4)) 3 $dueNow)) { throw 'auto backup not due after 3d' }
        if (Test-AutoBackupDue ($dueNow.AddDays(-6)) 7 $dueNow) { throw 'auto backup due too early 7d' }
        if (-not (Test-AutoBackupDue ($dueNow.AddDays(-8)) 7 $dueNow)) { throw 'auto backup not due after 7d' }
        $emptyAuto = Get-AutoBackupState (Join-Path $tempBase 'no-auto-backups')
        if ([int]$emptyAuto.Count -ne 0 -or $null -ne $emptyAuto.LastTime) { throw 'empty auto backup state' }

        $autoData = Join-Path $tempBase 'auto-data'
        $autoCache = Join-Path $tempBase 'auto-cache'
        $autoBackupDir = Join-Path $tempBase 'auto-backups'
        New-Item -ItemType Directory -Force -Path (Join-Path $autoData '7952987A'), $autoCache | Out-Null
        [IO.File]::WriteAllText((Join-Path $autoData '7952987A\settings.ini'), "[picture]`r`nupscaler = fsr`r`n", [Text.Encoding]::UTF8)
        [IO.File]::WriteAllText((Join-Path $autoCache 'cache.bin'), 'cache', [Text.Encoding]::ASCII)
        $autoList = @()
        for ($i = 0; $i -lt 7; $i++) {
            $ab = New-RecoveryBackup $autoData $autoCache $autoBackupDir 'Core 10' -Auto
            if ([IO.Path]::GetFileName([string]$ab.Path) -notmatch '^recovery-auto-\d{8}-\d{6}-\d{3}\.zip$') { throw 'auto backup filename' }
            $autoList += $ab
        }
        $manualBackup = New-RecoveryBackup $autoData $autoCache $autoBackupDir 'Core 10'
        if ([IO.Path]::GetFileName([string]$manualBackup.Path) -notmatch '^recovery-\d{8}-\d{6}-\d{3}\.zip$') { throw 'manual backup filename' }
        $autoInfo = Get-RecoveryBackupInfo $autoList[0].Path
        if (-not $autoInfo -or -not [bool](Get-ObjectProp $autoInfo 'auto' $false)) { throw 'auto backup manifest flag' }
        $manualInfo = Get-RecoveryBackupInfo $manualBackup.Path
        if (-not $manualInfo -or [bool](Get-ObjectProp $manualInfo 'auto' $false)) { throw 'manual backup manifest flag' }
        for ($i = 0; $i -lt $autoList.Count; $i++) {
            $it = Get-Item -LiteralPath $autoList[$i].Path
            $it.LastWriteTime = (Get-Date).AddMinutes(-$i)
        }
        $autoStateBefore = Get-AutoBackupState $autoBackupDir
        if ([int]$autoStateBefore.Count -ne 7 -or $null -eq $autoStateBefore.LastTime) { throw 'auto backup state count' }
        $autoRemoved = Remove-OldAutoBackups $autoBackupDir 5
        if ($autoRemoved -ne 2) { throw "auto backup prune count: $autoRemoved" }
        $autoStateAfter = Get-AutoBackupState $autoBackupDir
        if ([int]$autoStateAfter.Count -ne 5) { throw 'auto backup kept count' }
        if (-not (Test-Path -LiteralPath $manualBackup.Path -PathType Leaf)) { throw 'manual backup removed by retention' }
        if (Test-Path -LiteralPath $autoList[5].Path) { throw 'old auto backup 5 kept' }
        if (Test-Path -LiteralPath $autoList[6].Path) { throw 'old auto backup 6 kept' }
        if (-not (Test-Path -LiteralPath $autoList[0].Path -PathType Leaf)) { throw 'newest auto backup removed' }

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

if ($Maintenance) {
    try {
        $script:BuildRoot = Resolve-LauncherRoot $Root
        Update-StatePaths
        $script:Config = Read-LauncherConfig
        $script:SettingsPath = Resolve-SettingsPath $script:LocalAppData
        $script:GameDir = [string]$script:Config.gameDir
        try { Append-LauncherLog 'maintenance: begin' } catch { }
        if (-not (Get-HealthyInfo $script:StateDir) -and (Test-Path -LiteralPath (Join-Path $script:BuildRoot 'victory-amd.exe') -PathType Leaf)) {
            try {
                $snap = Save-HealthySnapshot $script:BuildRoot $script:StateDir $script:VersionLabel
                Append-LauncherLog ('maintenance: healthy snapshot copied=' + [string](Get-ObjectProp $snap 'copied' 0))
            } catch {
                Append-LauncherLog ('maintenance: healthy snapshot failed: ' + $_.Exception.Message)
            }
        }
        try {
            $crash = Invoke-CrashScan ([datetime]::MinValue) $null
            if ($crash) { Append-LauncherLog ('maintenance: crash report saved ' + [string]$crash.Report) }
        } catch {
            Append-LauncherLog ('maintenance: crash scan failed: ' + $_.Exception.Message)
        }
        try {
            $backupDir = Join-Path $script:StateDir 'recovery\backups'
            $intervalDays = Get-AutoBackupIntervalDays
            $state = Get-AutoBackupState $backupDir
            if (Test-AutoBackupDue $state.LastTime $intervalDays (Get-Date)) {
                $res = New-RecoveryBackup (Get-DataDirectory $script:LocalAppData) (Get-CacheDirectory $script:LocalAppData) $backupDir $script:VersionLabel -Auto
                $removed = Remove-OldAutoBackups $backupDir 5
                Append-LauncherLog ('maintenance: automatic backup created ' + [IO.Path]::GetFileName([string]$res.Path))
                if ($removed -gt 0) { Append-LauncherLog ('maintenance: removed old automatic backups ' + [string]$removed) }
            } else {
                Append-LauncherLog 'maintenance: automatic backup not due'
            }
        } catch {
            Append-LauncherLog ('maintenance: auto backup failed: ' + $_.Exception.Message)
        }
        Append-LauncherLog 'maintenance: done'
        exit 0
    } catch {
        try { Append-LauncherLog ('maintenance: error ' + $_.Exception.Message) } catch { }
        exit 1
    }
}

# Any startup error outside the final Initialize-Ui try/catch (for example a WPF
# XAML parse error) must be logged and shown instead of failing silently in the
# hidden PowerShell process started by the .exe stub.
trap {
    $trapMsg = [string]$_.Exception.Message
    $trapLine = 0
    $trapStack = ''
    try { $trapLine = [int]$_.InvocationInfo.ScriptLineNumber } catch { }
    try { $trapStack = [string]$_.ScriptStackTrace } catch { }
    $startupMsg = 'cyberpunk-rdna2 Launcher error: ' + $trapMsg + ' (line ' + [string]$trapLine + ')'
    try { Append-LauncherLog ('FATAL (line ' + [string]$trapLine + '): ' + $trapMsg + ' | ' + $trapStack) } catch { }
    try { Add-Type -AssemblyName PresentationFramework -ErrorAction SilentlyContinue } catch { }
    try { [System.Windows.MessageBox]::Show($startupMsg, 'cyberpunk-rdna2 Launcher', 'OK', 'Error') | Out-Null } catch { }
    exit 1
}
try { Append-LauncherLog ('startup: script begin root=' + [string]$script:BuildRoot) } catch { }

# ---------------------------------------------------------------------------
# WPF launcher UI
# ---------------------------------------------------------------------------
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml
Add-Type -AssemblyName System.Windows.Forms
try { [System.Windows.Media.RenderOptions]::ProcessRenderMode = [System.Windows.Interop.RenderMode]::SoftwareOnly } catch { }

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
$script:AutoMinimized = $false
$script:ActiveOut = ''
$script:ActiveErr = ''
$script:OutOffset = 0
$script:ErrOffset = 0
$script:AnimTick = 0
$script:SunGlow = $null
$script:RingA = $null
$script:RingB = $null
$script:HexShape = $null
$script:NeonLine = $null
$script:Shards = New-Object System.Collections.Generic.List[object]
$script:GridLines = New-Object System.Collections.Generic.List[object]
$script:AnimTimer = $null
$script:ProcTimer = $null
$script:StatusDirty = $false
$script:LogText = ''
$script:LangButtons = @{}
$script:ScanLines = New-Object System.Collections.Generic.List[object]
$script:Particles = New-Object System.Collections.Generic.List[object]

$script:BenchDurations = @(30, 60, 90)
$script:BenchDurationIndex = 1
$script:BenchSceneIndex = 0
$script:BenchRunChoices = @(1, 3)
$script:BenchRunsIndex = 0
$script:Bench = @{
    Active = $false; Finalized = $false; Csv = ''; StartedAt = $null;
    PeakVramMB = 0.0; VramSumMB = 0.0; VramSamples = 0; VramSource = 'N/A';
    PeakTempC = 0.0; TempSource = 'N/A'; PeakPowerW = 0.0; PowerSource = 'N/A'; LastSample = $null;
    Scene = ''; RunIndex = 0; RunTotal = 0; BatchId = ''
}
$script:BenchBatch = @{
    Active = $false; BatchId = ''; Scene = ''; Target = 0; Completed = 0;
    RunResults = @(); Duration = 0.0; PendingNext = $false; AutoClosing = $false; ClosingTicks = 0
}
$script:BenchNextTimer = $null
$script:BenchCloseTimer = $null
$script:BenchResults = @()
$script:BenchBatches = @()
$script:BenchSelectionInit = $false
$script:BenchIndexA = 0
$script:BenchIndexB = 0
$script:BenchRec = @{ Preset = ''; ReasonKey = '' }
$script:BenchProgress = @{ Key = 'bench_status_idle'; Args = @() }
$script:BenchTimer = $null
$script:RecBackups = @()
$script:RecIndex = 0
$script:LastCrash = $null
$script:LastReport = ''
$script:UpdRelease = $null
$script:UpdStatus = @{ Key = ''; Args = @() }
$script:UpdJob = $null
$script:UpdTimer = $null
$script:StartupTimer = $null
$script:MaintenanceProc = $null
$script:UpdDest = ''
$script:UpdActiveDest = ''
$script:UpdDownloadKind = 'package'
$script:UpdAssetSize = 0
$script:UpdAssetName = ''
$script:UpdDownloadBusy = $false
$script:UpdDownloadedVerified = $false
$script:UpdDownloadedSha = ''
$script:UpdDownloadExpectedSha = ''
$script:UpdInstallBusy = $false
$script:UpdChecked = $false
$script:ActiveStartedAt = $null
$script:ActivePanel = 'main'
$script:Busy = $false
$script:GitHubRepo = 'SajadEthan/victory-bogdy_beter'
$script:ReleasesUrl = 'https://github.com/SajadEthan/victory-bogdy_beter/releases'
$script:ReleaseApiUrl = 'https://api.github.com/repos/SajadEthan/victory-bogdy_beter/releases?per_page=30'

function New-HexBrush([string]$Hex) {
    $converter = New-Object System.Windows.Media.BrushConverter
    return $converter.ConvertFromString($Hex)
}

foreach ($def in $script:SettingDefs) { $script:DefsByKey[$def.Key] = $def }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        x:Name="MainWindow" Title="cyberpunk-rdna2 Launcher"
        Width="1360" Height="820" MinWidth="1000" MinHeight="640"
        WindowStartupLocation="CenterScreen"
        WindowStyle="None" Background="#04020A"
        ResizeMode="CanResize" ShowInTaskbar="True" FontFamily="Segoe UI"
        UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style x:Key="NeonButton" TargetType="Button">
      <Setter Property="Background" Value="#1A0D33"/>
      <Setter Property="Foreground" Value="#F7F2FF"/>
      <Setter Property="BorderBrush" Value="#FF2EA6"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="11,6"/>
      <Setter Property="MinHeight" Value="30"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="SnapsToDevicePixels" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" CornerRadius="8" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                    Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="BorderBrush" Value="#7FEAFF"/>
                <Setter TargetName="bd" Property="Background" Value="#2C1250"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#FF2EA6"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#FFD3EC"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsPressed" Value="True">
          <Setter Property="Foreground" Value="#08040F"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="AccentButton" TargetType="Button" BasedOn="{StaticResource NeonButton}">
      <Setter Property="Height" Value="46"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="BorderBrush" Value="#7FEAFF"/>
      <Setter Property="BorderThickness" Value="1.5"/>
      <Setter Property="Background" Value="#3A1356"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
    </Style>
    <Style x:Key="MiniButton" TargetType="Button" BasedOn="{StaticResource NeonButton}">
      <Setter Property="Width" Value="28"/>
      <Setter Property="Height" Value="26"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="MinHeight" Value="0"/>
    </Style>
    <Style x:Key="PresetButton" TargetType="Button" BasedOn="{StaticResource NeonButton}">
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Padding" Value="10,4"/>
      <Setter Property="BorderBrush" Value="#66FF2EA6"/>
      <Setter Property="Background" Value="#1E0D36"/>
    </Style>
    <Style x:Key="NavButton" TargetType="Button">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="#CFC0E6"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="12,5"/>
      <Setter Property="Margin" Value="0,0,4,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" CornerRadius="9" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                    Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#22FFFFFF"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#335CE8FF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#33FF2EA6"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="GlassPanel" TargetType="Border">
      <Setter Property="Background" Value="#C60B0618"/>
      <Setter Property="BorderBrush" Value="#3D7FEAFF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="14"/>
      <Setter Property="Padding" Value="12"/>
      <Setter Property="SnapsToDevicePixels" Value="True"/>
    </Style>
    <Style x:Key="InnerCard" TargetType="Border">
      <Setter Property="Background" Value="#73080514"/>
      <Setter Property="BorderBrush" Value="#24FFFFFF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="9"/>
      <Setter Property="Padding" Value="9,7"/>
    </Style>
    <Style x:Key="SectionHeader" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Foreground" Value="#7FEAFF"/>
      <Setter Property="Margin" Value="2,0,0,7"/>
    </Style>
    <Style x:Key="SmallText" TargetType="TextBlock">
      <Setter Property="FontSize" Value="10.5"/>
      <Setter Property="Foreground" Value="#B9A7CC"/>
      <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
    </Style>
    <Style x:Key="MetricValue" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Bahnschrift"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="FontSize" Value="19"/>
      <Setter Property="Foreground" Value="#5CE8FF"/>
    </Style>
    <Style x:Key="BodyText" TargetType="TextBlock">
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#E6DCF5"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True" Orientation="{TemplateBinding Orientation}">
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/>
                </Track.DecreaseRepeatButton>
                <Track.Thumb>
                  <Thumb Focusable="False">
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border Background="#665CE8FF" CornerRadius="4" Margin="1"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/>
                </Track.IncreaseRepeatButton>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#F0080514"/>
      <Setter Property="Foreground" Value="#F7F2FF"/>
      <Setter Property="BorderBrush" Value="#885CE8FF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="8,5"/>
      <Setter Property="FontSize" Value="11"/>
    </Style>
  </Window.Resources>
  <Border x:Name="OuterFrame" CornerRadius="18" BorderThickness="1.5" BorderBrush="#993B1A66" Background="#FA04020A">
    <Border.Effect>
      <DropShadowEffect Color="#B0FF2EA6" BlurRadius="34" ShadowDepth="0" Opacity="0.42"/>
    </Border.Effect>
    <Grid ClipToBounds="True">
      <Canvas x:Name="BgCanvas" ClipToBounds="True"/>
      <Rectangle x:Name="AuroraRect" IsHitTestVisible="False">
        <Rectangle.Fill>
          <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#CC07040F" Offset="0"/>
            <GradientStop Color="#A61B0B3A" Offset="0.45"/>
            <GradientStop Color="#B810041E" Offset="0.72"/>
            <GradientStop Color="#F204020A" Offset="1"/>
          </LinearGradientBrush>
        </Rectangle.Fill>
      </Rectangle>
      <Canvas x:Name="FxCanvas" IsHitTestVisible="False" ClipToBounds="True"/>
      <Grid x:Name="RootGrid">
        <Grid.RowDefinitions>
          <RowDefinition Height="70"/>
          <RowDefinition Height="40"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="44"/>
        </Grid.RowDefinitions>
        <Border Grid.Row="0" Background="#E80C0618" BorderBrush="#335CE8FF" BorderThickness="0,0,0,1">
          <Grid Margin="16,0">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel x:Name="TitleBrandPanel" Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center" FlowDirection="LeftToRight" Background="Transparent">
              <Border Background="#14FFFFFF" BorderBrush="#44FF2EA6" BorderThickness="1" CornerRadius="12" Padding="10,6" Margin="0,0,12,0">
                <Image x:Name="HeaderLogo" Height="38" MaxWidth="300" Stretch="Uniform" VerticalAlignment="Center"/>
              </Border>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="HeaderBrand" Text="cyberpunk-rdna2" FontFamily="Bahnschrift" FontWeight="Bold" FontSize="20" Foreground="#F7F2FF"/>
                <TextBlock x:Name="HeaderHint" Style="{StaticResource SmallText}" Foreground="#FF7FB0" FontFamily="Consolas" FontSize="10"/>
              </StackPanel>
            </StackPanel>
            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
              <Border x:Name="ThemeBadgeBorder" Background="#1AFFFFFF" BorderBrush="#555CE8FF" BorderThickness="1" CornerRadius="10" Padding="10,4" Margin="0,0,12,0" VerticalAlignment="Center">
                <TextBlock x:Name="ThemeBadge" FontSize="10.5" Foreground="#7FEAFF"/>
              </Border>
              <Button x:Name="LangEnBtn" Style="{StaticResource MiniButton}" Width="38" Margin="0,0,4,0"/>
              <Button x:Name="LangFaBtn" Style="{StaticResource MiniButton}" Width="38" Margin="0,0,10,0"/>
              <Button x:Name="MinBtn" Style="{StaticResource MiniButton}" Margin="0,0,4,0"/>
              <Button x:Name="MaxBtn" Style="{StaticResource MiniButton}" Margin="0,0,4,0"/>
              <Button x:Name="CloseBtn" Style="{StaticResource MiniButton}" BorderBrush="#CCFF5C7A" Margin="0,0,0,0"/>
            </StackPanel>
          </Grid>
        </Border>
        <Border Grid.Row="1" Background="#B8080512" BorderBrush="#225CE8FF" BorderThickness="0,0,0,1">
          <Grid Margin="14,0">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel x:Name="NavPanel" Grid.Column="0" Orientation="Horizontal" Margin="0" VerticalAlignment="Center">
              <Button x:Name="NavMainBtn" Style="{StaticResource NavButton}"/>
              <Button x:Name="NavAdvancedBtn" Style="{StaticResource NavButton}"/>
              <Button x:Name="NavBenchBtn" Style="{StaticResource NavButton}"/>
              <Button x:Name="NavRecoveryBtn" Style="{StaticResource NavButton}"/>
              <Button x:Name="NavUpdateBtn" Style="{StaticResource NavButton}"/>
            </StackPanel>
            <TextBlock x:Name="NavHintRight" Grid.Column="1" VerticalAlignment="Center" FontFamily="Consolas" FontSize="10" Foreground="#806D95" Text="RDNA 2 // RX 6800 XT"/>
          </Grid>
        </Border>
        <Grid x:Name="ContentGrid" Grid.Row="2" Margin="14,10,14,8">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="310"/>
            <ColumnDefinition Width="12"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="12"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="GameSectionTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="GameFolderLabel" FontSize="10.5" Foreground="#B9A7CC"/>
                <Border Background="#66070410" BorderBrush="#335CE8FF" BorderThickness="1" CornerRadius="8" Padding="8,6" Margin="0,4,0,7">
                  <TextBlock x:Name="GamePathText" FontSize="10.5" Foreground="#F7F2FF" TextWrapping="Wrap" MaxHeight="48" TextTrimming="CharacterEllipsis"/>
                </Border>
                <Grid Margin="0,0,0,10">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="7"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Button x:Name="DetectBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="BrowseBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="PresetsSectionTitle" Style="{StaticResource SectionHeader}"/>
                <Button x:Name="PresetSeriesSBtn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetSeriesSDesc" Style="{StaticResource SmallText}" Margin="3,0,0,7"/>
                <Button x:Name="PresetPS5Btn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetPS5Desc" Style="{StaticResource SmallText}" Margin="3,0,0,7"/>
                <Button x:Name="PresetPS5ProBtn" Style="{StaticResource PresetButton}" Margin="0,0,0,2"/>
                <TextBlock x:Name="PresetPS5ProDesc" Style="{StaticResource SmallText}" Margin="3,0,0,10"/>
                <TextBlock x:Name="BackupsLabel" Style="{StaticResource SectionHeader}"/>
                <Grid Margin="0,0,0,6">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions>
                  <Button x:Name="BackupPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#80070410" BorderBrush="#44A85CFF" BorderThickness="1" CornerRadius="7" Margin="4,0">
                    <TextBlock x:Name="BackupNameText" FontSize="10.5" Foreground="#D8C9EA" HorizontalAlignment="Center" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Margin="4,3"/>
                  </Border>
                  <Button x:Name="BackupNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <Grid Margin="0,0,0,9">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="7"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Button x:Name="BackupBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="RestoreBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <Button x:Name="ApplyBtn" Style="{StaticResource AccentButton}" Margin="0,0,0,7" Background="#2F1050" BorderBrush="#A85CFF"/>
                <Button x:Name="PrepareBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,7" Height="34"/>
                <Button x:Name="RunBtn" Style="{StaticResource AccentButton}" FontSize="16"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
          <Border Grid.Column="2" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="UpscaleSectionTitle" Style="{StaticResource SectionHeader}"/>
                <StackPanel x:Name="UpscaleRows"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
          <Border Grid.Column="4" Style="{StaticResource GlassPanel}">
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="132"/>
              </Grid.RowDefinitions>
              <ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <StackPanel>
                  <TextBlock x:Name="QualitySectionTitle" Style="{StaticResource SectionHeader}"/>
                  <StackPanel x:Name="QualityRows"/>
                </StackPanel>
              </ScrollViewer>
              <TextBlock x:Name="LogTitle" Grid.Row="1" Style="{StaticResource SectionHeader}" Margin="2,8,0,5"/>
              <Border Grid.Row="2" Background="#CD04020A" BorderBrush="#335CE8FF" BorderThickness="1" CornerRadius="9" Padding="6">
                <TextBox x:Name="LogBox" IsReadOnly="True" Background="Transparent" Foreground="#B9E9FF" BorderThickness="0"
                         FontFamily="Consolas" FontSize="10.5" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" AcceptsReturn="True"/>
              </Border>
            </Grid>
          </Border>
        </Grid>
        <Grid x:Name="AdvancedPanel" Grid.Row="2" Margin="14,10,14,8" Visibility="Collapsed">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="330"/>
            <ColumnDefinition Width="12"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" Style="{StaticResource GlassPanel}">
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
              </Grid.RowDefinitions>
              <StackPanel Grid.Row="0">
                <TextBlock x:Name="AdvTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="AdvIntro" Style="{StaticResource SmallText}" TextWrapping="Wrap" Margin="2,0,0,8"/>
              </StackPanel>
              <StackPanel Grid.Row="1" Margin="0,0,0,8">
                <TextBlock x:Name="AdvFilterLabel" Style="{StaticResource SmallText}" Margin="2,0,0,3"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="7"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <TextBox x:Name="AdvFilterBox" Grid.Column="0" Background="#80070410" Foreground="#F7F2FF" BorderBrush="#445CE8FF" BorderThickness="1"
                           Padding="7,5" FontSize="11.5" FontFamily="Segoe UI" CaretBrush="#5CE8FF"/>
                  <Button x:Name="AdvFilterClearBtn" Grid.Column="2" Style="{StaticResource NeonButton}" Padding="9,4"/>
                </Grid>
              </StackPanel>
              <ListBox x:Name="AdvCategoryList" Grid.Row="2" Background="Transparent" BorderThickness="0" Foreground="#E6DCF5"
                       FontFamily="Bahnschrift" FontSize="12.5" ScrollViewer.HorizontalScrollBarVisibility="Disabled"
                       ScrollViewer.VerticalScrollBarVisibility="Auto" Padding="0">
                <ListBox.ItemContainerStyle>
                  <Style TargetType="ListBoxItem">
                    <Setter Property="Padding" Value="10,8"/>
                    <Setter Property="Foreground" Value="#D8C9EA"/>
                    <Setter Property="Background" Value="Transparent"/>
                    <Setter Property="Margin" Value="0,0,0,3"/>
                    <Setter Property="Cursor" Value="Hand"/>
                    <Setter Property="Template">
                      <Setter.Value>
                        <ControlTemplate TargetType="ListBoxItem">
                          <Border x:Name="bd" CornerRadius="9" Background="{TemplateBinding Background}"
                                  BorderBrush="Transparent" BorderThickness="1" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                          </Border>
                          <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                              <Setter TargetName="bd" Property="Background" Value="#18FFFFFF"/>
                              <Setter TargetName="bd" Property="BorderBrush" Value="#335CE8FF"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                              <Setter TargetName="bd" Property="Background" Value="#33FF2EA6"/>
                              <Setter TargetName="bd" Property="BorderBrush" Value="#AA7FEAFF"/>
                              <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                          </ControlTemplate.Triggers>
                        </ControlTemplate>
                      </Setter.Value>
                    </Setter>
                  </Style>
                </ListBox.ItemContainerStyle>
              </ListBox>
            </Grid>
          </Border>
          <Border Grid.Column="2" Style="{StaticResource GlassPanel}">
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
              </Grid.RowDefinitions>
              <ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <StackPanel>
                  <TextBlock x:Name="AdvSectionTitle" Style="{StaticResource SectionHeader}"/>
                  <StackPanel x:Name="AdvRows"/>
                </StackPanel>
              </ScrollViewer>
              <TextBlock x:Name="AdvCountText" Grid.Row="1" Style="{StaticResource SmallText}" Margin="2,8,0,0"/>
            </Grid>
          </Border>
        </Grid>
        <Grid x:Name="BenchmarkPanel" Grid.Row="2" Margin="12,8,12,6" Visibility="Collapsed">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="390"/>
            <ColumnDefinition Width="10"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="BenchTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="BenchIntro" Style="{StaticResource SmallText}" TextWrapping="Wrap" Margin="0,0,0,8"/>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="BenchDurPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BenchDurText" FontSize="11.5" FontWeight="SemiBold" Foreground="#5CE8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Button x:Name="BenchDurNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <TextBlock x:Name="BenchSceneLabel" Style="{StaticResource SmallText}" Margin="0,0,0,2"/>
                <Grid Margin="0,0,0,6">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="BenchScenePrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BenchSceneText" FontSize="11.5" FontWeight="SemiBold" Foreground="#5CE8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Button x:Name="BenchSceneNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <TextBlock x:Name="BenchRunsLabel" Style="{StaticResource SmallText}" Margin="0,0,0,2"/>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="BenchRunsPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BenchRunsText" FontSize="11.5" FontWeight="SemiBold" Foreground="#5CE8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Button x:Name="BenchRunsNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <Button x:Name="BenchStartBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,6" Background="#2A0B2A" BorderBrush="#5CE8FF"/>
                <TextBlock x:Name="BenchProgressText" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <TextBlock x:Name="BenchRecTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="BenchRecText" Style="{StaticResource BodyText}" Margin="0,0,0,6"/>
                <Button x:Name="BenchApplyRecBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,10"/>
                <TextBlock x:Name="BenchSavedTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="BenchSavedCountText" Style="{StaticResource SmallText}" Margin="0,0,0,4"/>
                <Grid Margin="0,0,0,4">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock x:Name="BenchSelALabel" Grid.Column="0" VerticalAlignment="Center" FontSize="11" Foreground="#FF6B9E" Margin="0,0,6,0"/>
                  <Button x:Name="BenchPrevABtn" Grid.Column="1" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="2" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BenchSelAText" FontSize="10.5" Foreground="#D8C9EA" HorizontalAlignment="Center" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Margin="4,2"/>
                  </Border>
                  <Button x:Name="BenchNextABtn" Grid.Column="3" Style="{StaticResource MiniButton}"/>
                </Grid>
                <Grid Margin="0,0,0,6">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock x:Name="BenchSelBLabel" Grid.Column="0" VerticalAlignment="Center" FontSize="11" Foreground="#FF6B9E" Margin="0,0,6,0"/>
                  <Button x:Name="BenchPrevBBtn" Grid.Column="1" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="2" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="BenchSelBText" FontSize="10.5" Foreground="#D8C9EA" HorizontalAlignment="Center" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Margin="4,2"/>
                  </Border>
                  <Button x:Name="BenchNextBBtn" Grid.Column="3" Style="{StaticResource MiniButton}"/>
                </Grid>
                <TextBlock x:Name="BenchCompareText" Style="{StaticResource BodyText}"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
          <Border Grid.Column="2" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="BenchMetricsTitle" Style="{StaticResource SectionHeader}"/>
                <UniformGrid Columns="2" Margin="0,0,0,8">
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchAvgLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchAvgText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchLowLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchLowText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchMinLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchMinText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchP99Label" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchP99Text" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchVramLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchVramText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchTempLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchTempText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchPowerLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchPowerText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                  <Border Background="#140A24" BorderBrush="#5CE8FF22" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,0,6,6">
                    <StackPanel>
                      <TextBlock x:Name="BenchFramesLabel" Style="{StaticResource SmallText}"/>
                      <TextBlock x:Name="BenchFramesText" Style="{StaticResource MetricValue}" Text="--"/>
                    </StackPanel>
                  </Border>
                </UniformGrid>
                <TextBlock x:Name="BenchDetailText" Style="{StaticResource BodyText}" Margin="0,0,0,6"/>
                <TextBlock x:Name="BenchBatchTitle" Style="{StaticResource SectionHeader}" Margin="0,6,0,4"/>
                <TextBlock x:Name="BenchBatchText" Style="{StaticResource BodyText}" Margin="0,0,0,6"/>
                <TextBlock x:Name="BenchSensorNote" Style="{StaticResource SmallText}" TextWrapping="Wrap"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
        </Grid>
        <Grid x:Name="RecoveryPanel" Grid.Row="2" Margin="12,8,12,6" Visibility="Collapsed">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="10"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="RecBackupTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="RecBackupInfo" Style="{StaticResource SmallText}" TextWrapping="Wrap" Margin="0,0,0,8"/>
                <Grid Margin="0,0,0,5">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="RecPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="RecNameText" FontSize="10.5" Foreground="#D8C9EA" HorizontalAlignment="Center" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Margin="4,2"/>
                  </Border>
                  <Button x:Name="RecNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <TextBlock x:Name="RecBackupDetails" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <Grid Margin="0,0,0,6">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="RecCreateBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="RecRestoreBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <Button x:Name="RecOpenFolderBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,8"/>
                <TextBlock x:Name="RecAutoTitle" Style="{StaticResource SectionHeader}" Margin="0,6,0,4"/>
                <TextBlock x:Name="RecAutoLabel" Style="{StaticResource SmallText}" Margin="0,0,0,2"/>
                <Grid Margin="0,0,0,5">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="RecAutoPrevBtn" Grid.Column="0" Style="{StaticResource MiniButton}"/>
                  <Border Grid.Column="1" Background="#140A24" BorderBrush="#A85CFF44" BorderThickness="1" CornerRadius="4" Margin="4,0">
                    <TextBlock x:Name="RecAutoText" FontSize="11.5" FontWeight="SemiBold" Foreground="#5CE8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Button x:Name="RecAutoNextBtn" Grid.Column="2" Style="{StaticResource MiniButton}"/>
                </Grid>
                <TextBlock x:Name="RecAutoInfoText" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <TextBlock x:Name="RecStatusText" Style="{StaticResource BodyText}"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
          <Border Grid.Column="2" Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="RecCrashTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="RecCrashInfo" Style="{StaticResource SmallText}" TextWrapping="Wrap" Margin="0,0,0,6"/>
                <Grid Margin="0,0,0,6">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="RecScanBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="RecOpenReportBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="RecCrashDetails" Style="{StaticResource BodyText}" Margin="0,0,0,10"/>
                <TextBlock x:Name="RecHealthyTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="RecHealthyInfo" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="RecSaveHealthyBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="RecRollbackBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="RecHealthyNote" Style="{StaticResource SmallText}" TextWrapping="Wrap"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
        </Grid>
        <Grid x:Name="UpdatePanel" Grid.Row="2" Margin="12,8,12,6" Visibility="Collapsed">
          <Border Style="{StaticResource GlassPanel}">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
              <StackPanel>
                <TextBlock x:Name="UpdTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="UpdRepoText" Style="{StaticResource SmallText}" TextWrapping="Wrap" Margin="0,0,0,10"/>
                <TextBlock x:Name="UpdCurrentTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="UpdCurrentText" Style="{StaticResource BodyText}" Margin="0,0,0,10"/>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="UpdCheckBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="UpdOpenReleaseBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="UpdDownloadBtn" Grid.Column="4" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="UpdStatusText" Style="{StaticResource BodyText}" Margin="0,0,0,10"/>
                <TextBlock x:Name="UpdLatestTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="UpdLatestText" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <TextBlock x:Name="UpdFilesTitle" Style="{StaticResource SectionHeader}"/>
                <TextBlock x:Name="UpdFilesText" Style="{StaticResource BodyText}" Margin="0,0,0,8"/>
                <Grid Margin="0,0,0,8">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="6"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Button x:Name="UpdDownloadSourceBtn" Grid.Column="0" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="UpdDownloadLauncherBtn" Grid.Column="2" Style="{StaticResource NeonButton}"/>
                  <Button x:Name="UpdDownloadSumsBtn" Grid.Column="4" Style="{StaticResource NeonButton}"/>
                </Grid>
                <TextBlock x:Name="UpdProgressText" Style="{StaticResource BodyText}" Margin="0,0,0,10"/>
                <Button x:Name="UpdInstallBtn" Style="{StaticResource NeonButton}" Margin="0,0,0,8" Background="#2A0B2A" BorderBrush="#5CE8FF"/>
                <Button x:Name="UpdOpenFolderBtn" Style="{StaticResource NeonButton}"/>
              </StackPanel>
            </ScrollViewer>
          </Border>
        </Grid>
        <Border Grid.Row="3" Background="#E00A0618" BorderBrush="#FF2EA644" BorderThickness="0,1,0,0">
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

try { Append-LauncherLog 'startup: parsing xaml' } catch { }
$script:Window = [Windows.Markup.XamlReader]::Parse($xaml)
try { Append-LauncherLog 'startup: xaml parsed' } catch { }
function N([string]$Name) { return $script:Window.FindName($Name) }

$script:OuterFrame = N 'OuterFrame'
$script:BgCanvas = N 'BgCanvas'
$script:FxCanvas = N 'FxCanvas'
$script:AuroraRect = N 'AuroraRect'
$script:TitleBrandPanel = N 'TitleBrandPanel'
$script:HeaderLogo = N 'HeaderLogo'
$script:HeaderBrand = N 'HeaderBrand'
$script:HeaderHint = N 'HeaderHint'
$script:ThemeBadgeBorder = N 'ThemeBadgeBorder'
$script:ThemeBadge = N 'ThemeBadge'
$script:LangEnBtn = N 'LangEnBtn'
$script:LangFaBtn = N 'LangFaBtn'
$script:MinBtn = N 'MinBtn'
$script:MaxBtn = N 'MaxBtn'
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
$script:NavPanel = N 'NavPanel'
$script:NavMainBtn = N 'NavMainBtn'
$script:NavBenchBtn = N 'NavBenchBtn'
$script:NavRecoveryBtn = N 'NavRecoveryBtn'
$script:NavUpdateBtn = N 'NavUpdateBtn'
$script:NavAdvancedBtn = N 'NavAdvancedBtn'
$script:NavHintRight = N 'NavHintRight'
$script:AdvancedPanel = N 'AdvancedPanel'
$script:AdvTitle = N 'AdvTitle'
$script:AdvIntro = N 'AdvIntro'
$script:AdvFilterLabel = N 'AdvFilterLabel'
$script:AdvFilterBox = N 'AdvFilterBox'
$script:AdvFilterClearBtn = N 'AdvFilterClearBtn'
$script:AdvCategoryList = N 'AdvCategoryList'
$script:AdvSectionTitle = N 'AdvSectionTitle'
$script:AdvRows = N 'AdvRows'
$script:AdvCountText = N 'AdvCountText'
$script:BenchmarkPanel = N 'BenchmarkPanel'
$script:BenchTitle = N 'BenchTitle'
$script:BenchIntro = N 'BenchIntro'
$script:BenchDurPrevBtn = N 'BenchDurPrevBtn'
$script:BenchDurText = N 'BenchDurText'
$script:BenchDurNextBtn = N 'BenchDurNextBtn'
$script:BenchSceneLabel = N 'BenchSceneLabel'
$script:BenchScenePrevBtn = N 'BenchScenePrevBtn'
$script:BenchSceneText = N 'BenchSceneText'
$script:BenchSceneNextBtn = N 'BenchSceneNextBtn'
$script:BenchRunsLabel = N 'BenchRunsLabel'
$script:BenchRunsPrevBtn = N 'BenchRunsPrevBtn'
$script:BenchRunsText = N 'BenchRunsText'
$script:BenchRunsNextBtn = N 'BenchRunsNextBtn'
$script:BenchStartBtn = N 'BenchStartBtn'
$script:BenchProgressText = N 'BenchProgressText'
$script:BenchRecTitle = N 'BenchRecTitle'
$script:BenchRecText = N 'BenchRecText'
$script:BenchApplyRecBtn = N 'BenchApplyRecBtn'
$script:BenchSavedTitle = N 'BenchSavedTitle'
$script:BenchSavedCountText = N 'BenchSavedCountText'
$script:BenchSelALabel = N 'BenchSelALabel'
$script:BenchPrevABtn = N 'BenchPrevABtn'
$script:BenchSelAText = N 'BenchSelAText'
$script:BenchNextABtn = N 'BenchNextABtn'
$script:BenchSelBLabel = N 'BenchSelBLabel'
$script:BenchPrevBBtn = N 'BenchPrevBBtn'
$script:BenchSelBText = N 'BenchSelBText'
$script:BenchNextBBtn = N 'BenchNextBBtn'
$script:BenchCompareText = N 'BenchCompareText'
$script:BenchMetricsTitle = N 'BenchMetricsTitle'
$script:BenchAvgLabel = N 'BenchAvgLabel'
$script:BenchAvgText = N 'BenchAvgText'
$script:BenchLowLabel = N 'BenchLowLabel'
$script:BenchLowText = N 'BenchLowText'
$script:BenchMinLabel = N 'BenchMinLabel'
$script:BenchMinText = N 'BenchMinText'
$script:BenchP99Label = N 'BenchP99Label'
$script:BenchP99Text = N 'BenchP99Text'
$script:BenchVramLabel = N 'BenchVramLabel'
$script:BenchVramText = N 'BenchVramText'
$script:BenchTempLabel = N 'BenchTempLabel'
$script:BenchTempText = N 'BenchTempText'
$script:BenchPowerLabel = N 'BenchPowerLabel'
$script:BenchPowerText = N 'BenchPowerText'
$script:BenchFramesLabel = N 'BenchFramesLabel'
$script:BenchFramesText = N 'BenchFramesText'
$script:BenchDetailText = N 'BenchDetailText'
$script:BenchBatchTitle = N 'BenchBatchTitle'
$script:BenchBatchText = N 'BenchBatchText'
$script:BenchSensorNote = N 'BenchSensorNote'
$script:RecoveryPanel = N 'RecoveryPanel'
$script:RecBackupTitle = N 'RecBackupTitle'
$script:RecBackupInfo = N 'RecBackupInfo'
$script:RecPrevBtn = N 'RecPrevBtn'
$script:RecNameText = N 'RecNameText'
$script:RecNextBtn = N 'RecNextBtn'
$script:RecBackupDetails = N 'RecBackupDetails'
$script:RecCreateBtn = N 'RecCreateBtn'
$script:RecRestoreBtn = N 'RecRestoreBtn'
$script:RecOpenFolderBtn = N 'RecOpenFolderBtn'
$script:RecStatusText = N 'RecStatusText'
$script:RecAutoTitle = N 'RecAutoTitle'
$script:RecAutoLabel = N 'RecAutoLabel'
$script:RecAutoPrevBtn = N 'RecAutoPrevBtn'
$script:RecAutoText = N 'RecAutoText'
$script:RecAutoNextBtn = N 'RecAutoNextBtn'
$script:RecAutoInfoText = N 'RecAutoInfoText'
$script:RecCrashTitle = N 'RecCrashTitle'
$script:RecCrashInfo = N 'RecCrashInfo'
$script:RecScanBtn = N 'RecScanBtn'
$script:RecOpenReportBtn = N 'RecOpenReportBtn'
$script:RecCrashDetails = N 'RecCrashDetails'
$script:RecHealthyTitle = N 'RecHealthyTitle'
$script:RecHealthyInfo = N 'RecHealthyInfo'
$script:RecSaveHealthyBtn = N 'RecSaveHealthyBtn'
$script:RecRollbackBtn = N 'RecRollbackBtn'
$script:RecHealthyNote = N 'RecHealthyNote'
$script:UpdatePanel = N 'UpdatePanel'
$script:UpdTitle = N 'UpdTitle'
$script:UpdRepoText = N 'UpdRepoText'
$script:UpdCurrentTitle = N 'UpdCurrentTitle'
$script:UpdCurrentText = N 'UpdCurrentText'
$script:UpdCheckBtn = N 'UpdCheckBtn'
$script:UpdOpenReleaseBtn = N 'UpdOpenReleaseBtn'
$script:UpdDownloadBtn = N 'UpdDownloadBtn'
$script:UpdStatusText = N 'UpdStatusText'
$script:UpdLatestTitle = N 'UpdLatestTitle'
$script:UpdLatestText = N 'UpdLatestText'
$script:UpdFilesTitle = N 'UpdFilesTitle'
$script:UpdFilesText = N 'UpdFilesText'
$script:UpdDownloadSourceBtn = N 'UpdDownloadSourceBtn'
$script:UpdDownloadLauncherBtn = N 'UpdDownloadLauncherBtn'
$script:UpdDownloadSumsBtn = N 'UpdDownloadSumsBtn'
$script:UpdProgressText = N 'UpdProgressText'
$script:UpdInstallBtn = N 'UpdInstallBtn'
$script:UpdOpenFolderBtn = N 'UpdOpenFolderBtn'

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
Add-TextItem $script:NavMainBtn 'nav_main'
Add-TextItem $script:NavAdvancedBtn 'nav_advanced'
Add-TextItem $script:NavBenchBtn 'nav_benchmark'
Add-TextItem $script:NavRecoveryBtn 'nav_recovery'
Add-TextItem $script:NavUpdateBtn 'nav_update'
Add-TextItem $script:NavHintRight 'nav_hint_right'
Add-TextItem $script:AdvTitle 'advanced_title'
Add-TextItem $script:AdvIntro 'advanced_intro'
Add-TextItem $script:AdvFilterLabel 'advanced_filter'
Add-TextItem $script:AdvFilterClearBtn 'advanced_filter_clear'
Add-TextItem $script:BenchTitle 'bench_title'
Add-TextItem $script:BenchIntro 'bench_intro'
Add-TextItem $script:BenchSceneLabel 'bench_scene_label'
Add-TextItem $script:BenchRunsLabel 'bench_runs_label'
Add-TextItem $script:BenchStartBtn 'bench_start'
Add-TextItem $script:BenchRecTitle 'bench_rec_title'
Add-TextItem $script:BenchApplyRecBtn 'bench_apply_rec'
Add-TextItem $script:BenchSavedTitle 'bench_saved_title'
Add-TextItem $script:BenchSelALabel 'bench_sel_a'
Add-TextItem $script:BenchSelBLabel 'bench_sel_b'
Add-TextItem $script:BenchMetricsTitle 'bench_metrics_title'
Add-TextItem $script:BenchAvgLabel 'bench_metric_avg'
Add-TextItem $script:BenchLowLabel 'bench_metric_low1'
Add-TextItem $script:BenchMinLabel 'bench_metric_min'
Add-TextItem $script:BenchP99Label 'bench_metric_p99'
Add-TextItem $script:BenchVramLabel 'bench_metric_vram'
Add-TextItem $script:BenchTempLabel 'bench_metric_temp'
Add-TextItem $script:BenchPowerLabel 'bench_metric_power'
Add-TextItem $script:BenchFramesLabel 'bench_metric_frames'
Add-TextItem $script:BenchBatchTitle 'bench_batch_title'
Add-TextItem $script:BenchSensorNote 'bench_sensor_note'
Add-TextItem $script:RecBackupTitle 'rec_backup_title'
Add-TextItem $script:RecBackupInfo 'rec_backup_info'
Add-TextItem $script:RecCreateBtn 'rec_create'
Add-TextItem $script:RecRestoreBtn 'rec_restore_selected'
Add-TextItem $script:RecOpenFolderBtn 'rec_open_folder'
Add-TextItem $script:RecAutoTitle 'rec_auto_title'
Add-TextItem $script:RecAutoLabel 'rec_auto_label'
Add-TextItem $script:RecCrashTitle 'rec_crash_title'
Add-TextItem $script:RecCrashInfo 'rec_crash_info'
Add-TextItem $script:RecScanBtn 'rec_scan'
Add-TextItem $script:RecOpenReportBtn 'rec_open_report'
Add-TextItem $script:RecHealthyTitle 'rec_healthy_title'
Add-TextItem $script:RecSaveHealthyBtn 'rec_save_healthy'
Add-TextItem $script:RecRollbackBtn 'rec_rollback'
Add-TextItem $script:RecHealthyNote 'rec_healthy_note'
Add-TextItem $script:UpdTitle 'upd_title'
Add-TextItem $script:UpdRepoText 'upd_repo_text'
Add-TextItem $script:UpdCurrentTitle 'upd_current_title'
Add-TextItem $script:UpdCheckBtn 'upd_check'
Add-TextItem $script:UpdOpenReleaseBtn 'upd_open_release'
Add-TextItem $script:UpdDownloadBtn 'upd_download'
Add-TextItem $script:UpdLatestTitle 'upd_latest_title'
Add-TextItem $script:UpdFilesTitle 'upd_files_title'
Add-TextItem $script:UpdDownloadSourceBtn 'upd_download_source'
Add-TextItem $script:UpdDownloadLauncherBtn 'upd_download_launcher'
Add-TextItem $script:UpdDownloadSumsBtn 'upd_download_sums'
Add-TextItem $script:UpdInstallBtn 'upd_install'
Add-TextItem $script:UpdOpenFolderBtn 'upd_open_folder'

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
    $script:MaxBtn.Content = T 'maximize'
    $script:CloseBtn.Content = T 'close'
    $script:BackupPrevBtn.Content = '<'
    $script:BackupNextBtn.Content = '>'
    $script:BenchDurPrevBtn.Content = '<'
    $script:BenchDurNextBtn.Content = '>'
    $script:BenchScenePrevBtn.Content = '<'
    $script:BenchSceneNextBtn.Content = '>'
    $script:BenchRunsPrevBtn.Content = '<'
    $script:BenchRunsNextBtn.Content = '>'
    $script:BenchPrevABtn.Content = '<'
    $script:BenchNextABtn.Content = '>'
    $script:BenchPrevBBtn.Content = '<'
    $script:BenchNextBBtn.Content = '>'
    $script:RecPrevBtn.Content = '<'
    $script:RecNextBtn.Content = '>'
    $script:RecAutoPrevBtn.Content = '<'
    $script:RecAutoNextBtn.Content = '>'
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
    $panels = @($script:ContentGrid, $script:AdvancedPanel, $script:BenchmarkPanel, $script:RecoveryPanel, $script:UpdatePanel)
    if ($script:Lang -eq 'fa') {
        foreach ($panel in $panels) {
            $panel.FlowDirection = [System.Windows.FlowDirection]::RightToLeft
        }
        $script:NavPanel.FlowDirection = [System.Windows.FlowDirection]::RightToLeft
        $script:StatusText.FlowDirection = [System.Windows.FlowDirection]::RightToLeft
        $script:StatusText.FontFamily = [System.Windows.Media.FontFamily]::new('Tahoma')
        $script:Window.FontFamily = [System.Windows.Media.FontFamily]::new('Tahoma')
        $script:LogBox.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
    } else {
        foreach ($panel in $panels) {
            $panel.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        }
        $script:NavPanel.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        $script:StatusText.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        $script:StatusText.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI')
        $script:Window.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI')
    }
    $script:LangEnBtn.BorderBrush = if ($script:Lang -eq 'en') { New-HexBrush '#5CE8FF' } else { New-HexBrush '#FF2EA6' }
    $script:LangFaBtn.BorderBrush = if ($script:Lang -eq 'fa') { New-HexBrush '#5CE8FF' } else { New-HexBrush '#FF2EA6' }
    try { $script:AdvCategoryList.ItemsSource = @($script:AdvCategories | ForEach-Object { T ([string]$_.TitleKey) }) } catch { }
    try { Update-AdvCategory } catch { }
    Refresh-BenchmarkUi
    Refresh-RecoveryUi
    Refresh-UpdateUi
    Update-NavHighlight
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
    $border.Background = New-HexBrush '#2A0B1830'
    $border.BorderBrush = New-HexBrush '#FFFFFF16'
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.CornerRadius = [System.Windows.CornerRadius]::new(8)
    $border.Padding = [System.Windows.Thickness]::new(9, 4, 6, 4)
    $border.Margin = [System.Windows.Thickness]::new(0, 0, 0, 6)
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
    $desc.Foreground = New-HexBrush '#A794C4'
    $desc.Text = T $Def.Desc
    $desc.TextTrimming = [System.Windows.TextTrimming]::CharacterEllipsis
    $desc.MaxWidth = 168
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
    $val.Width = 148
    $val.TextAlignment = [System.Windows.TextAlignment]::Center
    $val.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $val.FontSize = 11.5
    $val.FontWeight = [System.Windows.FontWeights]::SemiBold
    $val.Foreground = New-HexBrush '#7FEAFF'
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
$advDefs = @($script:SettingDefs | Where-Object { $_.Section -like 'adv_*' })
foreach ($def in $upscaleDefs) { $script:UpscaleRows.Children.Add((New-SettingRow $def)) | Out-Null }
foreach ($def in $qualityDefs) { $script:QualityRows.Children.Add((New-SettingRow $def)) | Out-Null }
foreach ($def in $advDefs) { $script:AdvRows.Children.Add((New-SettingRow $def)) | Out-Null }

$script:AdvCategories = @(
    @{ Key = 'adv_display'; Section = 'adv_display'; TitleKey = 'adv_cat_display' },
    @{ Key = 'adv_render'; Section = 'adv_render'; TitleKey = 'adv_cat_render' },
    @{ Key = 'adv_system'; Section = 'adv_system'; TitleKey = 'adv_cat_system' }
)
$script:AdvCategoryIndex = 0

function Update-AdvCategory {
    if (-not $script:AdvRows) { return }
    $filter = ''
    try { $filter = [string]$script:AdvFilterBox.Text } catch { }
    $filter = $filter.Trim().ToLowerInvariant()
    $cat = $script:AdvCategories[[Math]::Min($script:AdvCategoryIndex, $script:AdvCategories.Count - 1)]
    $count = 0
    $rows = @()
    try { $rows = @($script:AdvRows.Children) } catch { }
    for ($i = 0; $i -lt [Math]::Min($rows.Count, $advDefs.Count); $i++) {
        $def = $advDefs[$i]
        $visible = $true
        if ($filter) {
            $needle = ($def.Key + ' ' + (T $def.Label) + ' ' + (T $def.Desc)).ToLowerInvariant()
            $visible = $needle.Contains($filter)
        } else {
            $visible = ([string]$def.Section -eq [string]$cat.Section)
        }
        $row = $rows[$i]
        if ($row -is [System.Windows.Controls.Border]) {
            try { $row.Tag = [string]$def.Key } catch { }
            $row.Visibility = if ($visible) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        }
        if ($visible) { $count++ }
    }
    $titleKey = if ($filter) { 'advanced_filter_all' } else { [string]$cat.TitleKey }
    $script:AdvSectionTitle.Text = T $titleKey
    $script:AdvCountText.Text = Format-Text (T 'advanced_count_format') @([string]$count, [string]$advDefs.Count)
}

$script:AdvCategoryList.ItemsSource = @($script:AdvCategories | ForEach-Object { T ([string]$_.TitleKey) })
$script:AdvCategoryList.SelectedIndex = 0
try { Update-AdvCategory } catch { Append-LauncherLog ('ERROR adv category: ' + $_.Exception.Message) }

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

function Update-NavHighlight {
    $pairs = @(
        @{ Button = $script:NavMainBtn; Name = 'main' },
        @{ Button = $script:NavAdvancedBtn; Name = 'advanced' },
        @{ Button = $script:NavBenchBtn; Name = 'benchmark' },
        @{ Button = $script:NavRecoveryBtn; Name = 'recovery' },
        @{ Button = $script:NavUpdateBtn; Name = 'update' }
    )
    foreach ($pair in $pairs) {
        if ([string]$pair.Name -eq $script:ActivePanel) {
            $pair.Button.BorderBrush = New-HexBrush '#7FEAFF'
            $pair.Button.Background = New-HexBrush '#2F1050'
            $pair.Button.Foreground = New-HexBrush '#FFFFFF'
        } else {
            $pair.Button.BorderBrush = New-HexBrush '#22FFFFFF'
            $pair.Button.Background = New-HexBrush 'Transparent'
            $pair.Button.Foreground = New-HexBrush '#D8C9EA'
        }
    }
}

function Set-Panel([string]$Name) {
    $map = @{ main = $script:ContentGrid; advanced = $script:AdvancedPanel; benchmark = $script:BenchmarkPanel; recovery = $script:RecoveryPanel; update = $script:UpdatePanel }
    if (-not $map.ContainsKey($Name)) { $Name = 'main' }
    foreach ($key in $map.Keys) {
        if ($key -eq $Name) { $map[$key].Visibility = [System.Windows.Visibility]::Visible }
        else { $map[$key].Visibility = [System.Windows.Visibility]::Collapsed }
    }
    $script:ActivePanel = $Name
    Update-NavHighlight
    $panel = $map[$Name]
    try {
        $panel.Opacity = 0
        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation
        $fade.From = 0.0
        $fade.To = 1.0
        $fade.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(220))
        $panel.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    } catch { }
    if ($Name -eq 'advanced') { try { Update-AdvCategory } catch { } }
    elseif ($Name -eq 'benchmark') { Refresh-BenchmarkUi }
    elseif ($Name -eq 'recovery') { Refresh-RecoveryUi }
    elseif ($Name -eq 'update') { Refresh-UpdateUi }
}

function Format-PresetLabel([string]$Name) {
    if ($script:Presets.Contains($Name)) { return (T $script:Presets[$Name].LabelKey) }
    return $Name
}

function Set-BenchProgress([string]$Key, [object[]]$Values = @()) {
    $script:BenchProgress = @{ Key = $Key; Args = $Values }
    $script:BenchProgressText.Text = Format-Text (T $Key) $Values
}

function Update-BenchMetrics($Result) {
    if (-not $Result) {
        $script:BenchAvgText.Text = '--'
        $script:BenchLowText.Text = '--'
        $script:BenchMinText.Text = '--'
        $script:BenchP99Text.Text = '--'
        $script:BenchVramText.Text = '--'
        $script:BenchTempText.Text = '--'
        $script:BenchPowerText.Text = '--'
        $script:BenchFramesText.Text = '--'
        $script:BenchDetailText.Text = ''
        $script:BenchSensorNote.Text = T 'bench_sensor_note'
        $script:BenchRecText.Text = T 'bench_rec_none'
        $script:BenchApplyRecBtn.IsEnabled = $false
        $script:BenchRec = @{ Preset = ''; ReasonKey = '' }
        return
    }
    $script:BenchAvgText.Text = Format-BenchValue (Get-ObjectProp $Result 'avg_fps' 0) 1 '' $true
    $script:BenchLowText.Text = Format-BenchValue (Get-ObjectProp $Result 'low1_fps' 0) 1 '' $true
    $script:BenchMinText.Text = Format-BenchValue (Get-ObjectProp $Result 'min_fps' 0) 1 '' $true
    $script:BenchP99Text.Text = Format-BenchValue (Get-ObjectProp $Result 'p99_ms' 0) 2 ' ms' $true
    $script:BenchVramText.Text = Format-BenchValue (Get-ObjectProp $Result 'vram_peak_mb' 0) 0 ' MB' $false
    $script:BenchTempText.Text = Format-BenchValue (Get-ObjectProp $Result 'temp_peak_c' 0) 1 ' C' $false
    $script:BenchPowerText.Text = Format-BenchValue (Get-ObjectProp $Result 'power_peak_w' 0) 1 ' W' $false
    $frames = [string](Get-ObjectProp $Result 'frames' 0)
    $seconds = Format-Inv (Get-ObjectProp $Result 'seconds' 0) 1
    $script:BenchFramesText.Text = Format-Text (T 'bench_frames_value') @($frames, $seconds)
    $gpuName = [string](Get-ObjectProp $Result 'gpu_name' 'Unknown GPU')
    $gpuMem = Format-BenchValue (Get-ObjectProp $Result 'gpu_memory_mb' 0) 0 ' MB' $false
    $driver = [string](Get-ObjectProp $Result 'gpu_driver' '-')
    if (-not $driver) { $driver = '-' }
    $fgPct = Format-Inv ((Convert-InvDouble (Get-ObjectProp $Result 'fg_share' 0)) * 100.0) 0
    $currentPreset = [string](Get-ObjectProp $Result 'preset_current' 'default')
    $recommended = [string](Get-ObjectProp $Result 'preset_recommended' 'ps5')
    if (-not $recommended) { $recommended = 'ps5' }
    $recLabel = Format-PresetLabel $recommended
    $script:BenchDetailText.Text = Format-Text (T 'bench_detail_format') @($gpuName, $gpuMem, $driver, $fgPct, $currentPreset, $recLabel)
    $vSrc = [string](Get-ObjectProp $Result 'vram_source' 'N/A')
    $tSrc = [string](Get-ObjectProp $Result 'temp_source' 'N/A')
    $pSrc = [string](Get-ObjectProp $Result 'power_source' 'N/A')
    $script:BenchSensorNote.Text = (T 'bench_sensor_note') + "`n" + (Format-Text (T 'bench_sensor_sources') @($vSrc, $tSrc, $pSrc))
    $reason = [string](Get-ObjectProp $Result 'reason_key' '')
    if (-not $reason) { $reason = 'bench_reason_ps5' }
    $script:BenchRec = @{ Preset = $recommended; ReasonKey = $reason }
    $script:BenchRecText.Text = (T 'bench_rec_prefix') + ' ' + $recLabel + ' - ' + (T $reason)
    $script:BenchApplyRecBtn.IsEnabled = ($script:Presets.Contains($recommended) -and ((-not $script:Busy) -or [bool]$script:Bench.Finalized))
}

function Refresh-BenchBatchUi {
    if (-not $script:BenchBatchText) { return }
    if ([bool]$script:BenchBatch.Active -and [int]$script:BenchBatch.Target -gt 1) {
        $script:BenchBatchText.Text = Format-Text (T 'bench_batch_in_progress') @([string]$script:BenchBatch.Completed, [string]$script:BenchBatch.Target, (Get-BenchSceneDisplay ([string]$script:BenchBatch.Scene)))
        return
    }
    $batches = @()
    try { $batches = @(Load-BenchBatches $script:StateDir) } catch { $batches = @() }
    $script:BenchBatches = $batches
    if ($batches.Count -eq 0) { $script:BenchBatchText.Text = T 'bench_batch_none'; return }
    $script:BenchBatchText.Text = Format-BenchBatchSummary $batches[$batches.Count - 1]
}

function Move-BenchSelection([string]$Which, [int]$Step) {
    $count = $script:BenchResults.Count
    if ($count -eq 0) { return }
    if ($Which -eq 'A') {
        $script:BenchIndexA = ($script:BenchIndexA + $Step + $count) % $count
        $scene = Get-BenchSceneKey $script:BenchResults[$script:BenchIndexA]
        $neighbor = Get-BenchSceneNeighborIndex $script:BenchResults $script:BenchIndexA $scene $Step $script:BenchIndexA
        if ($neighbor -ge 0) {
            $script:BenchIndexB = $neighbor
        } elseif ($script:BenchIndexB -eq $script:BenchIndexA -and $count -gt 1) {
            $script:BenchIndexB = ($script:BenchIndexA + $Step + $count) % $count
        }
    } else {
        $sceneA = Get-BenchSceneKey $script:BenchResults[$script:BenchIndexA]
        $neighbor = Get-BenchSceneNeighborIndex $script:BenchResults $script:BenchIndexB $sceneA $Step $script:BenchIndexA
        if ($neighbor -ge 0) {
            $script:BenchIndexB = $neighbor
        } elseif ($count -gt 1) {
            $idx = $script:BenchIndexB
            $tries = 0
            while ($tries -lt $count) {
                $idx = ($idx + $Step + $count) % $count
                $tries++
                if ($idx -ne $script:BenchIndexA) { break }
            }
            $script:BenchIndexB = $idx
        }
    }
    Refresh-BenchmarkUi
}

function Refresh-BenchmarkUi {
    if ($script:BenchDurations.Count -eq 0) { $script:BenchDurations = @(30, 60, 90) }
    $script:BenchDurationIndex = [Math]::Max(0, [Math]::Min($script:BenchDurations.Count - 1, $script:BenchDurationIndex))
    $script:BenchDurText.Text = Format-Text (T 'bench_dur_value') @($script:BenchDurations[$script:BenchDurationIndex])
    if ($script:BenchScenes.Count -eq 0) { $script:BenchScenes = @('city', 'driving', 'interior') }
    $script:BenchSceneIndex = [Math]::Max(0, [Math]::Min($script:BenchScenes.Count - 1, $script:BenchSceneIndex))
    $script:BenchSceneText.Text = Get-BenchSceneDisplay ([string]$script:BenchScenes[$script:BenchSceneIndex])
    if ($script:BenchRunChoices.Count -eq 0) { $script:BenchRunChoices = @(1, 3) }
    $script:BenchRunsIndex = [Math]::Max(0, [Math]::Min($script:BenchRunChoices.Count - 1, $script:BenchRunsIndex))
    if ([int]$script:BenchRunChoices[$script:BenchRunsIndex] -gt 1) { $script:BenchRunsText.Text = T 'bench_runs_multi' }
    else { $script:BenchRunsText.Text = T 'bench_runs_single' }
    $script:BenchProgressText.Text = Format-Text (T ([string]$script:BenchProgress.Key)) $script:BenchProgress.Args
    $script:BenchResults = @()
    try { $script:BenchResults = @(Load-BenchResults $script:StateDir) } catch { $script:BenchResults = @() }
    if (-not $script:BenchSelectionInit -and $script:BenchResults.Count -gt 0) {
        $init = Get-BenchInitialIndices $script:BenchResults
        $script:BenchIndexA = [int]$init.A
        $script:BenchIndexB = [int]$init.B
        $script:BenchSelectionInit = $true
    }
    if ($script:BenchResults.Count -eq 0) {
        $script:BenchIndexA = 0
        $script:BenchIndexB = 0
        $script:BenchSavedCountText.Text = T 'bench_saved_none'
        $script:BenchSelAText.Text = T 'bench_none'
        $script:BenchSelBText.Text = T 'bench_none'
        $script:BenchCompareText.Text = T 'bench_compare_same'
        Update-BenchMetrics $null
        Refresh-BenchBatchUi
        return
    }
    $script:BenchIndexA = [Math]::Max(0, [Math]::Min($script:BenchResults.Count - 1, $script:BenchIndexA))
    $script:BenchIndexB = [Math]::Max(0, [Math]::Min($script:BenchResults.Count - 1, $script:BenchIndexB))
    $script:BenchSavedCountText.Text = Format-Text (T 'bench_saved_count') @($script:BenchResults.Count, (Get-BenchmarkDir $script:StateDir))
    $script:BenchSelAText.Text = Format-BenchResultLabel $script:BenchResults[$script:BenchIndexA] $script:BenchIndexA
    $script:BenchSelBText.Text = Format-BenchResultLabel $script:BenchResults[$script:BenchIndexB] $script:BenchIndexB
    $script:BenchCompareText.Text = Get-BenchComparisonText
    Update-BenchMetrics $script:BenchResults[$script:BenchIndexA]
    Refresh-BenchBatchUi
}

function Start-BenchmarkRun([string]$Scene, [int]$RunIndex, [int]$RunTotal, [string]$BatchId) {
    $benchDir = Get-BenchmarkDir $script:StateDir
    New-Item -ItemType Directory -Force -Path $benchDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $csv = Join-Path $benchDir ('bench-' + $stamp + '.frames.csv')
    if (Test-Path -LiteralPath $csv -PathType Leaf) { Remove-Item -LiteralPath $csv -Force }
    $script:Bench = @{
        Active = $true; Finalized = $false; Csv = $csv; StartedAt = (Get-Date);
        PeakVramMB = 0.0; VramSumMB = 0.0; VramSamples = 0; VramSource = 'N/A';
        PeakTempC = 0.0; TempSource = 'N/A'; PeakPowerW = 0.0; PowerSource = 'N/A'; LastSample = $null;
        Scene = $Scene; RunIndex = $RunIndex; RunTotal = $RunTotal; BatchId = $BatchId
    }
    $oldEnv = [Environment]::GetEnvironmentVariable('BOGDY_FRAME_CSV', 'Process')
    [Environment]::SetEnvironmentVariable('BOGDY_FRAME_CSV', $csv, 'Process')
    $started = $false
    try { $started = Start-ToolProcess 'benchmark' }
    finally {
        if ($null -eq $oldEnv) { [Environment]::SetEnvironmentVariable('BOGDY_FRAME_CSV', $null, 'Process') }
        else { [Environment]::SetEnvironmentVariable('BOGDY_FRAME_CSV', $oldEnv, 'Process') }
    }
    if (-not $started) {
        $script:Bench.Active = $false
        return $false
    }
    if ($RunTotal -gt 1) {
        Set-BenchProgress 'bench_status_waiting_world_multi' @([string]$RunIndex, [string]$RunTotal)
        Add-Log (Format-Text (T 'bench_log_started_multi') @([string]$RunIndex, [string]$RunTotal, $csv))
    } else {
        Set-BenchProgress 'bench_status_waiting_world'
        Add-Log (Format-Text (T 'bench_log_started') @($csv))
    }
    if ($script:BenchTimer) { $script:BenchTimer.Start() }
    Set-Status (T 'status_benchmark_started')
    Refresh-BenchBatchUi
    return $true
}

function Start-Benchmark {
    if ($script:Busy -or $script:ActiveProcess) { Set-Status (T 'status_wait'); return }
    if (-not (Test-GameFolder $script:GameDir)) {
        Set-Status (T 'status_no_game')
        Add-Log (T 'status_no_game')
        return
    }
    $running = Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue
    if ($running) {
        Set-Status (T 'status_game_running')
        Add-Log (T 'status_game_running')
        return
    }
    $scene = [string]$script:BenchScenes[$script:BenchSceneIndex]
    $runs = [int]$script:BenchRunChoices[$script:BenchRunsIndex]
    if ($runs -lt 1) { $runs = 1 }
    if ($runs -gt 1) {
        $script:BenchBatch = @{
            Active = $true; BatchId = (Get-Date -Format 'yyyyMMdd-HHmmss-fff'); Scene = $scene; Target = $runs; Completed = 0;
            RunResults = @(); Duration = [double]$script:BenchDurations[$script:BenchDurationIndex];
            PendingNext = $false; AutoClosing = $false; ClosingTicks = 0
        }
    } else {
        $script:BenchBatch = @{
            Active = $false; BatchId = ''; Scene = ''; Target = 0; Completed = 0;
            RunResults = @(); Duration = 0.0; PendingNext = $false; AutoClosing = $false; ClosingTicks = 0
        }
    }
    $ok = $false
    try { $ok = Start-BenchmarkRun $scene 1 $runs ([string]$script:BenchBatch.BatchId) } catch { $ok = $false }
    if (-not $ok) {
        $script:BenchBatch.Active = $false
        $script:BenchBatch.PendingNext = $false
        $script:BenchBatch.AutoClosing = $false
        $script:BenchBatch.RunResults = @()
        Set-BenchProgress 'bench_status_incomplete' @((T 'bench_incomplete_start'))
        Refresh-BenchBatchUi
    }
}

function Close-BenchGameForNextRun {
    $procs = @(Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) { return }
    foreach ($p in $procs) {
        try { if ($p.MainWindowHandle -ne [IntPtr]::Zero) { $null = $p.CloseMainWindow() } } catch { }
    }
    $script:BenchBatch.AutoClosing = $true
    $script:BenchBatch.ClosingTicks = 0
    if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Start() }
}

function Update-BenchCloseTimer {
    if (-not [bool]$script:BenchBatch.Active -or -not [bool]$script:BenchBatch.PendingNext) {
        if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
        return
    }
    $script:BenchBatch.ClosingTicks = [int]$script:BenchBatch.ClosingTicks + 1
    $procs = @(Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) {
        if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
        return
    }
    if ([int]$script:BenchBatch.ClosingTicks -ge 5) {
        foreach ($p in $procs) { try { $p.Kill() } catch { } }
        if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
    }
}

function Start-BenchNextRunFromBatch {
    if ($script:BenchNextTimer) { $script:BenchNextTimer.Stop() }
    if (-not [bool]$script:BenchBatch.Active -or -not [bool]$script:BenchBatch.PendingNext) { return }
    $script:BenchBatch.PendingNext = $false
    $script:BenchBatch.AutoClosing = $false
    $script:BenchBatch.ClosingTicks = 0
    $target = [int]$script:BenchBatch.Target
    $runIndex = [int]$script:BenchBatch.Completed + 1
    $scene = [string]$script:BenchBatch.Scene
    $batchId = [string]$script:BenchBatch.BatchId
    $ok = $false
    try { $ok = Start-BenchmarkRun $scene $runIndex $target $batchId } catch { $ok = $false }
    if (-not $ok) {
        $script:BenchBatch.Active = $false
        $script:BenchBatch.PendingNext = $false
        $script:BenchBatch.AutoClosing = $false
        $script:BenchBatch.RunResults = @()
        Set-BenchProgress 'bench_status_incomplete' @((T 'bench_incomplete_start'))
        Refresh-BenchmarkUi
        Set-Busy $false
        if ($script:Window.WindowState -eq [System.Windows.WindowState]::Minimized) {
            $script:Window.WindowState = [System.Windows.WindowState]::Normal
            $script:Window.Activate() | Out-Null
        }
    }
}

function Update-BenchmarkTimer {
    if (-not $script:Bench.Active) {
        if ($script:BenchTimer) { $script:BenchTimer.Stop() }
        return
    }
    $now = Get-Date
    if ($null -eq $script:Bench.LastSample -or ($now - $script:Bench.LastSample).TotalSeconds -ge 3) {
        $script:Bench.LastSample = $now
        try {
            $sample = Get-SensorSample
            if ($null -ne $sample.VramMB) {
                $v = [double]$sample.VramMB
                if ($v -gt [double]$script:Bench.PeakVramMB) { $script:Bench.PeakVramMB = $v }
                $script:Bench.VramSumMB = [double]$script:Bench.VramSumMB + $v
                $script:Bench.VramSamples = [int]$script:Bench.VramSamples + 1
                $script:Bench.VramSource = [string]$sample.VramSource
            }
            if ($null -ne $sample.TempC) {
                $t = [double]$sample.TempC
                if ($t -gt [double]$script:Bench.PeakTempC) {
                    $script:Bench.PeakTempC = $t
                    $script:Bench.TempSource = [string]$sample.TempSource
                }
            }
            if ($null -ne $sample.PowerW) {
                $p = [double]$sample.PowerW
                if ($p -gt [double]$script:Bench.PeakPowerW) {
                    $script:Bench.PeakPowerW = $p
                    $script:Bench.PowerSource = [string]$sample.PowerSource
                }
            }
        } catch { }
    }
    $rows = @()
    try { $rows = @(Read-FrameCsv ([string]$script:Bench.Csv)) } catch { $rows = @() }
    $worldRows = @($rows | Where-Object { $_.InWorld })
    if ($worldRows.Count -eq 0) {
        if ([int]$script:Bench.RunTotal -gt 1) { Set-BenchProgress 'bench_status_waiting_world_multi' @([string]$script:Bench.RunIndex, [string]$script:Bench.RunTotal) }
        else { Set-BenchProgress 'bench_status_waiting_world' }
        return
    }
    $startUs = [double]$worldRows[0].TUs
    $lastUs = [double]$worldRows[$worldRows.Count - 1].TUs
    $elapsed = ($lastUs - $startUs) / 1000000.0
    $duration = [double]$script:BenchDurations[$script:BenchDurationIndex]
    if ($elapsed -ge $duration) {
        Complete-Benchmark $null
        return
    }
    if ([int]$script:Bench.RunTotal -gt 1) {
        Set-BenchProgress 'bench_status_running_multi' @([string]$script:Bench.RunIndex, [string]$script:Bench.RunTotal, (Format-Inv $elapsed 1), [string]$duration)
    } else {
        Set-BenchProgress 'bench_status_running' @((Format-Inv $elapsed 1), [string]$duration)
    }
}

function Complete-Benchmark([object]$ExitCode = $null) {
    if (-not $script:Bench.Active -or $script:Bench.Finalized) {
        if ($script:BenchTimer) { $script:BenchTimer.Stop() }
        return
    }
    $script:Bench.Finalized = $true
    $script:Bench.Active = $false
    if ($script:BenchTimer) { $script:BenchTimer.Stop() }
    $duration = [double]$script:BenchDurations[$script:BenchDurationIndex]
    $csv = [string]$script:Bench.Csv
    $runTotal = [int]$script:Bench.RunTotal
    $runIndex = [int]$script:Bench.RunIndex
    if ($runTotal -le 0) { $runTotal = 1; $runIndex = 1 }
    $sceneKey = [string]$script:Bench.Scene
    if ($script:BenchScenes -notcontains $sceneKey) { $sceneKey = [string]$script:BenchScenes[$script:BenchSceneIndex] }
    $allRows = @()
    try { $allRows = @(Read-FrameCsv $csv) } catch { $allRows = @() }
    $worldRows = @($allRows | Where-Object { $_.InWorld })
    $stats = $null
    if ($allRows.Count -gt 0 -and $worldRows.Count -gt 0) {
        try { $stats = Get-CsvBenchmarkStats $csv $duration $true } catch { $stats = $null }
    }
    if (-not $stats) {
        if ($allRows.Count -eq 0) { $reason = T 'bench_incomplete_no_frames' }
        elseif ($worldRows.Count -eq 0) { $reason = T 'bench_incomplete_no_world' }
        else { $reason = T 'bench_incomplete_too_short' }
        if ($runTotal -gt 1) {
            Set-BenchProgress 'bench_status_incomplete_multi' @([string]$runIndex, [string]$runTotal, $reason)
            $script:BenchBatch.Active = $false
            $script:BenchBatch.PendingNext = $false
            $script:BenchBatch.AutoClosing = $false
            $script:BenchBatch.RunResults = @()
            if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
            if ($script:BenchNextTimer) { $script:BenchNextTimer.Stop() }
        } else {
            Set-BenchProgress 'bench_status_incomplete' @($reason)
        }
        $msg = $script:BenchProgressText.Text
        Add-Log $msg
        Set-Status $msg
        Refresh-BenchBatchUi
        if ($script:Window.WindowState -eq [System.Windows.WindowState]::Minimized) {
            $script:Window.WindowState = [System.Windows.WindowState]::Normal
            $script:Window.Activate() | Out-Null
        }
        return
    }
    $gpu = Get-GpuInfo
    $pc = 'default'
    try {
        $vals = Read-IniValues $script:SettingsPath
        if ($vals.ContainsKey('ray_tracing') -and $vals['ray_tracing']) { $pc = [string]$vals['ray_tracing'] }
    } catch { }
    $rec = Get-PresetRecommendation $stats ([double]$script:Bench.PeakVramMB) ([double]$script:Bench.PeakTempC) ([double]$gpu.MemoryMB)
    $avgVram = 0.0
    if ([int]$script:Bench.VramSamples -gt 0) { $avgVram = [Math]::Round(([double]$script:Bench.VramSumMB / [int]$script:Bench.VramSamples), 1) }
    $result = [ordered]@{
        id = (Get-Date -Format 'yyyyMMdd-HHmmss-fff'); date = (Get-Date).ToString('o'); duration_s = $duration;
        avg_fps = $stats.AvgFps; low1_fps = $stats.Low1Fps; low01_fps = $stats.Low01Fps; min_fps = $stats.MinFps;
        p99_ms = $stats.P99Ms; max_frame_ms = $stats.MaxFrameMs; seconds = $stats.Seconds; frames = $stats.Frames; fg_share = $stats.FgShare;
        vram_peak_mb = [Math]::Round([double]$script:Bench.PeakVramMB, 1); vram_avg_mb = $avgVram; vram_source = [string]$script:Bench.VramSource;
        temp_peak_c = [Math]::Round([double]$script:Bench.PeakTempC, 1); temp_source = [string]$script:Bench.TempSource;
        power_peak_w = [Math]::Round([double]$script:Bench.PeakPowerW, 1); power_source = [string]$script:Bench.PowerSource;
        gpu_name = [string]$gpu.Name; gpu_driver = [string]$gpu.Driver; gpu_memory_mb = [int]$gpu.MemoryMB;
        preset_current = $pc; preset_recommended = [string]$rec.Preset; reason_key = [string]$rec.ReasonKey;
        settings = (Get-CurrentSettingsSummary); csv = [IO.Path]::GetFileName($csv); exit_code = $ExitCode;
        scene = $sceneKey; batch_id = [string]$script:Bench.BatchId; run_index = $runIndex; run_total = $runTotal
    }
    $existing = @()
    try { $existing = @(Load-BenchResults $script:StateDir) } catch { $existing = @() }
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($item in $existing) { $list.Add($item) }
    $list.Add($result)
    $array = $list.ToArray()
    if ($array.Count -gt 40) { $array = $array[($array.Count - 40)..($array.Count - 1)] }
    try {
        Save-BenchResults $script:StateDir $array
        $script:BenchSelectionInit = $true
        $script:BenchResults = @(Load-BenchResults $script:StateDir)
        $init = Get-BenchInitialIndices $script:BenchResults
        $script:BenchIndexA = [int]$init.A
        $script:BenchIndexB = [int]$init.B
        $avgText = Format-Inv $stats.AvgFps 1
        $lowText = Format-Inv $stats.Low1Fps 1
        $savedNewest = $null
        if ($script:BenchResults.Count -gt 0) { $savedNewest = $script:BenchResults[$script:BenchResults.Count - 1] }
        if ($runTotal -gt 1 -and [bool]$script:BenchBatch.Active) {
            $runList = New-Object System.Collections.Generic.List[object]
            foreach ($rr in @($script:BenchBatch.RunResults)) { $runList.Add($rr) }
            if ($savedNewest) { $runList.Add($savedNewest) }
            $script:BenchBatch.RunResults = $runList.ToArray()
            $script:BenchBatch.Completed = [int]$script:BenchBatch.Completed + 1
            $done = [int]$script:BenchBatch.Completed
            $target = [int]$script:BenchBatch.Target
            if ($done -lt $target) {
                $script:BenchBatch.PendingNext = $true
                $script:BenchBatch.AutoClosing = $true
                Set-BenchProgress 'bench_status_run_done_multi' @([string]$done, [string]$target, $avgText, $lowText)
                Add-Log (Format-Text (T 'bench_log_saved_multi') @([string]$done, [string]$target, [string]$rec.Preset, $avgText, $lowText))
                Refresh-BenchmarkUi
                Set-Status $script:BenchProgressText.Text
                if ($script:ActiveProcess) { Close-BenchGameForNextRun }
                return
            }
            $summary = Get-BenchBatchSummary $script:BenchBatch.RunResults $sceneKey ([string]$script:BenchBatch.BatchId) $duration
            if ($summary) {
                try { Save-BenchBatch $script:StateDir $summary } catch { Add-Log (Format-Text (T 'status_error') @($_.Exception.Message)) }
            }
            $summaryAvg = Format-Inv (Get-ObjectProp $summary 'avg_fps' 0) 1
            $summaryLow = Format-Inv (Get-ObjectProp $summary 'low1_fps' 0) 1
            $summaryWorst = Format-Inv (Get-ObjectProp $summary 'worst_low1_fps' 0) 1
            $summaryScore = Format-Inv (Get-ObjectProp $summary 'consistency_score' 0) 1
            Set-BenchProgress 'bench_status_batch_done' @([string]$target, $summaryAvg, $summaryLow, $summaryWorst, $summaryScore)
            Add-Log (Format-Text (T 'bench_log_batch_saved') @([string]$target, (Get-BenchSceneDisplay $sceneKey), $summaryAvg, $summaryLow, $summaryWorst, $summaryScore))
            $script:BenchBatch.Active = $false
            $script:BenchBatch.PendingNext = $false
            $script:BenchBatch.AutoClosing = $false
            $script:BenchBatch.RunResults = @()
            if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
        } else {
            Set-BenchProgress 'bench_status_done' @($avgText, $lowText)
            Add-Log (Format-Text (T 'bench_log_saved') @([string]$rec.Preset, $avgText, $lowText))
        }
        Refresh-BenchmarkUi
        Set-Status $script:BenchProgressText.Text
    } catch {
        if ([bool]$script:BenchBatch.Active) {
            $script:BenchBatch.Active = $false
            $script:BenchBatch.PendingNext = $false
            $script:BenchBatch.AutoClosing = $false
            $script:BenchBatch.RunResults = @()
            if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
            if ($script:BenchNextTimer) { $script:BenchNextTimer.Stop() }
        }
        Set-BenchProgress 'bench_status_incomplete' @($_.Exception.Message)
        Add-Log $script:BenchProgressText.Text
        Set-Status $script:BenchProgressText.Text
        Refresh-BenchBatchUi
    }
    if ($script:Window.WindowState -eq [System.Windows.WindowState]::Minimized) {
        $script:Window.WindowState = [System.Windows.WindowState]::Normal
        $script:Window.Activate() | Out-Null
    }
}

function Refresh-RecoveryUi {
    Ensure-ZipTypes
    $script:RecBackupInfo.Text = Format-Text (T 'rec_backup_info') @((Get-DataDirectory $script:LocalAppData), (Get-CacheDirectory $script:LocalAppData))
    $script:RecCrashInfo.Text = Format-Text (T 'rec_crash_info') @((Get-LogsDirectory $script:LocalAppData))
    $backupRoot = Join-Path $script:StateDir 'recovery\backups'
    $script:RecBackups = @()
    if (Test-Path -LiteralPath $backupRoot -PathType Container) {
        $script:RecBackups = @(Get-ChildItem -LiteralPath $backupRoot -Filter 'recovery-*.zip' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    }
    if ($script:RecBackups.Count -eq 0) {
        $script:RecIndex = 0
        $script:RecNameText.Text = T 'no_backups'
        $script:RecBackupDetails.Text = T 'rec_no_backups'
        $script:RecRestoreBtn.IsEnabled = $false
    } else {
        if ($script:RecIndex -ge $script:RecBackups.Count) { $script:RecIndex = 0 }
        if ($script:RecIndex -lt 0) { $script:RecIndex = $script:RecBackups.Count - 1 }
        $file = $script:RecBackups[$script:RecIndex]
        $script:RecNameText.Text = $file.Name
        $info = Get-RecoveryBackupInfo $file.FullName
        $size = Format-Inv ([double]$file.Length / 1MB) 2
        if ($info) {
            $script:RecBackupDetails.Text = Format-Text (T 'rec_backup_details') @((Format-ShortDate ([string](Get-ObjectProp $info 'created' ''))), [string](Get-ObjectProp $info 'version' '-'), [string](Get-ObjectProp $info 'data_files' 0), [string](Get-ObjectProp $info 'cache_files' 0), $size, $file.Name)
        } else {
            $script:RecBackupDetails.Text = (T 'rec_backup_no_manifest') + "`n" + (Format-Text (T 'rec_backup_details_short') @($size, $file.Name))
        }
        $script:RecRestoreBtn.IsEnabled = (-not $script:Busy)
    }
    if ($script:LastCrash -and $script:LastReport) {
        $details = New-Object System.Collections.Generic.List[string]
        $details.Add((Format-Text (T 'rec_crash_report') @([string]$script:LastReport)))
        $exit = Get-ObjectProp $script:LastCrash 'ExitCode' $null
        $hex = [string](Get-ObjectProp $script:LastCrash 'ExitHex' '')
        if ($null -ne $exit) { $details.Add((T 'rec_crash_exit') + ' ' + [string]$exit + ' ' + $hex) }
        $logPath = [string](Get-ObjectProp $script:LastCrash 'LogPath' '')
        if ($logPath) { $details.Add((T 'rec_crash_log') + ' ' + $logPath) }
        $markers = @(Get-ObjectProp $script:LastCrash 'Markers' @())
        foreach ($m in $markers) { if ($m) { $details.Add('  - ' + [string]$m) } }
        $script:RecCrashDetails.Text = ($details -join "`n")
    } else {
        $script:RecCrashDetails.Text = T 'rec_crash_none'
    }
    $healthy = $null
    try { $healthy = Get-HealthyInfo $script:StateDir } catch { $healthy = $null }
    if ($healthy) {
        $script:RecHealthyInfo.Text = Format-Text (T 'rec_healthy_info') @([string](Get-ObjectProp $healthy 'version' '-'), (Format-ShortDate ([string](Get-ObjectProp $healthy 'created' ''))), [string](Get-ObjectProp $healthy 'copied' 0))
        $script:RecRollbackBtn.IsEnabled = (-not $script:Busy)
    } else {
        $script:RecHealthyInfo.Text = T 'rec_healthy_none'
        $script:RecRollbackBtn.IsEnabled = $false
    }
    $autoDays = Get-AutoBackupIntervalDays
    $script:RecAutoText.Text = Format-AutoBackupDays $autoDays
    $autoState = Get-AutoBackupState $backupRoot
    $lastAutoText = T 'rec_auto_never'
    if ($null -ne $autoState.LastTime) { $lastAutoText = ([datetime]$autoState.LastTime).ToString('yyyy-MM-dd HH:mm') }
    $script:RecAutoInfoText.Text = Format-Text (T 'rec_auto_info') @($lastAutoText, [string]$autoState.Count, '5')
    $script:RecAutoPrevBtn.IsEnabled = (-not $script:Busy)
    $script:RecAutoNextBtn.IsEnabled = (-not $script:Busy)
    $script:RecCreateBtn.IsEnabled = (-not $script:Busy)
    $script:RecScanBtn.IsEnabled = (-not $script:Busy)
    $script:RecOpenReportBtn.IsEnabled = $true
    $script:RecSaveHealthyBtn.IsEnabled = (-not $script:Busy)
}

function Step-AutoBackupInterval([int]$Step) {
    $choices = @(1, 3, 7)
    $cur = Get-AutoBackupIntervalDays
    $idx = [Array]::IndexOf($choices, $cur)
    if ($idx -lt 0) { $idx = 1 }
    $idx = ($idx + $Step + $choices.Count) % $choices.Count
    $newDays = [int]$choices[$idx]
    $script:Config.autoBackupDays = $newDays
    try { Write-LauncherConfig $script:Config } catch { }
    $msg = Format-Text (T 'rec_auto_saved') @((Format-AutoBackupDays $newDays))
    $script:RecStatusText.Text = $msg
    Add-Log $msg
    Set-Status $msg
    Refresh-RecoveryUi
}

function Invoke-AutoBackup {
    $backupDir = Join-Path $script:StateDir 'recovery\backups'
    $intervalDays = Get-AutoBackupIntervalDays
    $state = Get-AutoBackupState $backupDir
    if (-not (Test-AutoBackupDue $state.LastTime $intervalDays (Get-Date))) { return $null }
    try {
        $res = New-RecoveryBackup (Get-DataDirectory $script:LocalAppData) (Get-CacheDirectory $script:LocalAppData) $backupDir $script:VersionLabel -Auto
        $removed = Remove-OldAutoBackups $backupDir 5
        $name = [IO.Path]::GetFileName([string]$res.Path)
        $msg = Format-Text (T 'rec_auto_created') @($name)
        if ($script:RecStatusText) { $script:RecStatusText.Text = $msg }
        Add-Log $msg
        if ($removed -gt 0) { Add-Log (Format-Text (T 'log_auto_backup_pruned') @([string]$removed)) }
        Refresh-RecoveryUi
        return $res
    } catch {
        $errMsg = Format-Text (T 'rec_auto_failed') @($_.Exception.Message)
        if ($script:RecStatusText) { $script:RecStatusText.Text = $errMsg }
        Add-Log $errMsg
        Refresh-RecoveryUi
        return $null
    }
}

function New-RecoveryBackupUi {
    try {
        $res = New-RecoveryBackup (Get-DataDirectory $script:LocalAppData) (Get-CacheDirectory $script:LocalAppData) (Join-Path $script:StateDir 'recovery\backups') $script:VersionLabel
        $script:RecIndex = 0
        Refresh-RecoveryUi
        $msg = Format-Text (T 'rec_backup_created') @([IO.Path]::GetFileName([string]$res.Path), [string]$res.DataFiles, [string]$res.CacheFiles)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
    } catch {
        $msg = Format-Text (T 'status_error') @($_.Exception.Message)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
    }
}

function Restore-RecoveryBackupUi {
    if ($script:RecBackups.Count -eq 0) {
        $script:RecStatusText.Text = T 'rec_no_backups'
        Set-Status (T 'rec_no_backups')
        return
    }
    $chosen = $script:RecBackups[$script:RecIndex].FullName
    try {
        $res = Restore-RecoveryBackup $chosen (Get-DataDirectory $script:LocalAppData) (Get-CacheDirectory $script:LocalAppData)
        $msg = Format-Text (T 'rec_backup_restored') @([IO.Path]::GetFileName($chosen), [string](Get-ObjectProp $res 'Restored' 0))
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Load-UiFromSettings
        Refresh-Backups
        Refresh-RecoveryUi
        Set-Status $msg
    } catch {
        $msg = Format-Text (T 'status_error') @($_.Exception.Message)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
    }
}

function Scan-CrashUi([datetime]$Since = ([datetime]::MinValue), $ExitCode = $null, [bool]$Silent = $false) {
    try {
        $found = Invoke-CrashScan $Since $ExitCode
        if ($found) {
            $script:LastCrash = $found.Crash
            $script:LastReport = [string]$found.Report
            $msg = Format-Text (T 'status_crash_report') @([string]$found.Report)
            $script:RecStatusText.Text = $msg
            Add-Log (Format-Text (T 'log_crash_report') @([string]$found.Report))
            if (-not $Silent) { Set-Status $msg }
        } elseif (-not $Silent) {
            $script:RecStatusText.Text = T 'rec_crash_none'
            Set-Status (T 'rec_crash_none')
        }
        Refresh-RecoveryUi
        return $found
    } catch {
        if (-not $Silent) {
            $msg = Format-Text (T 'status_error') @($_.Exception.Message)
            $script:RecStatusText.Text = $msg
            Add-Log $msg
            Set-Status $msg
        }
        return $null
    }
}

function Save-HealthyUi {
    try {
        $manifest = Save-HealthySnapshot $script:BuildRoot $script:StateDir $script:VersionLabel
        $msg = Format-Text (T 'rec_healthy_saved') @([string](Get-ObjectProp $manifest 'copied' 0), $script:VersionLabel)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
        Refresh-RecoveryUi
    } catch {
        $msg = Format-Text (T 'status_error') @($_.Exception.Message)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
    }
}

function Rollback-HealthyUi {
    try {
        $pre = Restore-HealthySnapshot $script:BuildRoot $script:StateDir
        $msg = Format-Text (T 'rec_healthy_rolled') @([string]$pre)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        try { Load-UiFromSettings } catch { }
        Refresh-Backups
        Refresh-RecoveryUi
        Set-Status $msg
    } catch {
        $msg = Format-Text (T 'status_error') @($_.Exception.Message)
        $script:RecStatusText.Text = $msg
        Add-Log $msg
        Set-Status $msg
    }
}

function Set-UpdateStatus([string]$Key, [object[]]$Values = @()) {
    $script:UpdStatus = @{ Key = $Key; Args = $Values }
    if ($Key) { $script:UpdStatusText.Text = Format-Text (T $Key) $Values } else { $script:UpdStatusText.Text = '' }
}

function Refresh-UpdateUi {
    $cur = Get-CurrentReleaseInfo $script:BuildRoot
    $script:UpdRepoText.Text = Format-Text (T 'upd_repo_text') @($script:GitHubRepo)
    $commit = [string]$cur.Commit
    if (-not $commit) { $commit = '-' }
    $zip = [string]$cur.Zip
    if (-not $zip) { $zip = '-' }
    $sha = [string]$cur.Sha256
    if (-not $sha) { $sha = '-' }
    $script:UpdCurrentText.Text = Format-Text (T 'upd_current_format') @([string]$cur.Version, [string]$cur.Tag, $commit, $zip, $sha)
    if ($script:UpdStatus.Key) { $script:UpdStatusText.Text = Format-Text (T ([string]$script:UpdStatus.Key)) $script:UpdStatus.Args }
    else { $script:UpdStatusText.Text = '' }
    if ($script:UpdRelease) {
        $r = $script:UpdRelease
        $assetName = [string]$r.AssetName
        if (-not $assetName) { $assetName = '-' }
        $sizeText = '-'
        if ([int64]$r.AssetSize -gt 0) { $sizeText = Format-Inv ([double]$r.AssetSize / 1MB) 2 }
        $shaText = [string]$r.Sha256
        if (-not $shaText) { $shaText = '-' }
        $script:UpdLatestText.Text = Format-Text (T 'upd_latest_format') @([string]$r.Tag, [string]$r.Name, (Format-ShortDate ([string]$r.Published)), $assetName, $sizeText, $shaText, [string]$r.HtmlUrl)
        $files = Get-ObjectProp $script:UpdRelease 'Files' @{}
        if ($files -isnot [System.Collections.IDictionary]) { $files = @{} }
        $fileLines = New-Object System.Collections.Generic.List[string]
        foreach ($pair in @(@('Package', 'upd_file_package'), @('Source', 'upd_file_source'), @('Launcher', 'upd_file_launcher'), @('Sums', 'upd_file_sums'))) {
            $kind = [string]$pair[0]
            if ($files.ContainsKey($kind)) {
                $f = $files[$kind]
                $fileSize = '-'
                if ([int64](Get-ObjectProp $f 'Size' 0) -gt 0) { $fileSize = Format-Inv ([double](Get-ObjectProp $f 'Size' 0) / 1MB) 2 }
                $fileLines.Add((Format-Text (T 'upd_file_line') @((T ([string]$pair[1])), [string](Get-ObjectProp $f 'Name' '-'), $fileSize)))
            }
        }
        if ($fileLines.Count -gt 0) { $script:UpdFilesText.Text = ($fileLines -join "`n") } else { $script:UpdFilesText.Text = T 'upd_files_none' }
    } else {
        $script:UpdLatestText.Text = T 'upd_latest_unknown'
        $script:UpdFilesText.Text = T 'upd_files_unknown'
    }
    if (-not $script:UpdDownloadBusy -and -not $script:UpdInstallBusy) { $script:UpdProgressText.Text = '' }
    $busyAny = ($script:UpdDownloadBusy -or $script:UpdInstallBusy)
    $verified = ([bool]$script:UpdDownloadedVerified) -and (-not [string]::IsNullOrWhiteSpace([string]$script:UpdDest)) -and (Test-Path -LiteralPath ([string]$script:UpdDest) -PathType Leaf)
    $files = @{}
    if ($script:UpdRelease) {
        $files = Get-ObjectProp $script:UpdRelease 'Files' @{}
        if ($files -isnot [System.Collections.IDictionary]) { $files = @{} }
    }
    $script:UpdCheckBtn.IsEnabled = (-not $busyAny)
    $script:UpdOpenReleaseBtn.IsEnabled = (($null -ne $script:UpdRelease) -and (-not $script:UpdInstallBusy))
    $script:UpdDownloadBtn.IsEnabled = ((-not $busyAny) -and ($null -ne $script:UpdRelease) -and [bool]$script:UpdRelease.AssetUrl)
    $script:UpdDownloadSourceBtn.IsEnabled = ((-not $busyAny) -and $files.ContainsKey('Source'))
    $script:UpdDownloadLauncherBtn.IsEnabled = ((-not $busyAny) -and $files.ContainsKey('Launcher'))
    $script:UpdDownloadSumsBtn.IsEnabled = ((-not $busyAny) -and $files.ContainsKey('Sums'))
    $script:UpdOpenFolderBtn.IsEnabled = (-not $busyAny)
    $script:UpdInstallBtn.IsEnabled = ($verified -and (-not $busyAny))
}

function Check-Updates {
    $cur = Get-CurrentReleaseInfo $script:BuildRoot
    Set-UpdateStatus 'upd_status_checking'
    try {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
        $headers = @{ 'User-Agent' = 'cyberpunk-rdna2-launcher'; 'Accept' = 'application/vnd.github+json' }
        $releases = @(Invoke-RestMethod -Uri $script:ReleaseApiUrl -Headers $headers -TimeoutSec 20 -ErrorAction Stop)
    } catch {
        $script:UpdChecked = $true
        Set-UpdateStatus 'upd_status_error' @($_.Exception.Message)
        return
    }
    $best = $null
    $bestNum = -1
    foreach ($rel in $releases) {
        if ($null -eq $rel) { continue }
        if ([bool](Get-ObjectProp $rel 'draft' $false)) { continue }
        $tag = [string](Get-ObjectProp $rel 'tag_name' '')
        $num = Get-ReleaseCoreNumber $tag
        if ($null -eq $best -or $num -gt $bestNum) {
            $best = $rel
            $bestNum = $num
        } elseif ($num -eq $bestNum) {
            $prevDate = [string](Get-ObjectProp $best 'published_at' '')
            $thisDate = [string](Get-ObjectProp $rel 'published_at' '')
            if ($thisDate -gt $prevDate) { $best = $rel }
        }
    }
    $script:UpdChecked = $true
    if (-not $best) {
        $script:UpdRelease = $null
        Set-UpdateStatus 'upd_status_no_release' @($script:GitHubRepo)
        Refresh-UpdateUi
        return
    }
    $tag = [string](Get-ObjectProp $best 'tag_name' '')
    $files = Get-ReleaseFiles $releases $best $bestNum
    $pkg = $null
    if ($files.ContainsKey('Package')) { $pkg = $files['Package'] }
    $sumsUrl = ''
    if ($files.ContainsKey('Sums')) { $sumsUrl = [string]$files['Sums'].Url }
    $script:UpdRelease = @{
        Tag = $tag
        Name = [string](Get-ObjectProp $best 'name' $tag)
        Published = [string](Get-ObjectProp $best 'published_at' '')
        HtmlUrl = [string](Get-ObjectProp $best 'html_url' $script:ReleasesUrl)
        Prerelease = [bool](Get-ObjectProp $best 'prerelease' $false)
        AssetName = $(if ($pkg) { [string]$pkg.Name } else { '' })
        AssetSize = $(if ($pkg) { [int64]$pkg.Size } else { [int64]0 })
        AssetUrl = $(if ($pkg) { [string]$pkg.Url } else { '' })
        Sha256 = $(if ($pkg) { [string]$pkg.Sha256 } else { '' })
        SumsUrl = $sumsUrl
        Files = $files
        Relation = (Compare-ReleaseTags ([string]$cur.Tag) $tag)
    }
    $relation = [string]$script:UpdRelease.Relation
    if ($relation -eq 'update') { Set-UpdateStatus 'upd_status_available' @($tag, [string]$cur.Tag) }
    elseif ($relation -eq 'newer') { Set-UpdateStatus 'upd_status_newer' @([string]$cur.Tag, $tag) }
    elseif ($relation -eq 'different') { Set-UpdateStatus 'upd_status_different' @($tag, [string]$cur.Tag) }
    else { Set-UpdateStatus 'upd_status_latest' @($tag) }
    Add-Log (Format-Text (T 'log_update_check') @($tag))
    Refresh-UpdateUi
}

function Start-ReleaseFileDownload([string]$Kind) {
    if ($script:UpdDownloadBusy) { return }
    if (-not $script:UpdRelease) {
        Set-UpdateStatus 'upd_need_check'
        return
    }
    $entry = $null
    if ($Kind -eq 'package') {
        if (-not $script:UpdRelease.AssetUrl) { Set-UpdateStatus 'upd_need_check'; return }
        $entry = @{
            Name = [string]$script:UpdRelease.AssetName; Size = [int64]$script:UpdRelease.AssetSize;
            Url = [string]$script:UpdRelease.AssetUrl; Sha256 = [string]$script:UpdRelease.Sha256
        }
    } else {
        $files = Get-ObjectProp $script:UpdRelease 'Files' @{}
        if ($files -is [System.Collections.IDictionary] -and $files.ContainsKey($Kind)) { $entry = $files[$Kind] }
        if ($null -eq $entry -or -not [string](Get-ObjectProp $entry 'Url' '')) {
            Set-UpdateStatus 'upd_file_missing' @((T ('upd_file_' + $Kind)))
            return
        }
    }
    $destDir = Join-Path $script:StateDir 'updates'
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    $assetName = [IO.Path]::GetFileName([string](Get-ObjectProp $entry 'Name' ''))
    if (-not $assetName) { Set-UpdateStatus 'upd_need_check'; return }
    $dest = Join-Path $destDir $assetName
    if (Test-Path -LiteralPath $dest -PathType Leaf) { Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue }
    $url = [string](Get-ObjectProp $entry 'Url' '')
    $sha = [string](Get-ObjectProp $entry 'Sha256' '')
    $sumsUrl = [string]$script:UpdRelease.SumsUrl
    $script:UpdActiveDest = $dest
    $script:UpdDownloadKind = $Kind
    $script:UpdAssetSize = [int64](Get-ObjectProp $entry 'Size' 0)
    $script:UpdAssetName = $assetName
    if ($Kind -eq 'package') {
        $script:UpdDest = $dest
        $script:UpdDownloadedVerified = $false
        $script:UpdDownloadedSha = ''
        $script:UpdDownloadExpectedSha = ''
    }
    $script:UpdDownloadBusy = $true
    try {
        $script:UpdJob = Start-Job -ScriptBlock {
            param($DownloadUrl, $Target, $ExpectedSha, $Sums, $Name)
            $ErrorActionPreference = 'Stop'
            try {
                $ProgressPreference = 'SilentlyContinue'
                try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
                Invoke-WebRequest -Uri $DownloadUrl -OutFile $Target -UseBasicParsing -Headers @{ 'User-Agent' = 'cyberpunk-rdna2-launcher' }
                $actual = Get-PathSha256Hex $Target
                $expected = $ExpectedSha
                if (-not $expected -and $Sums) {
                    try {
                        $txt = (Invoke-WebRequest -Uri $Sums -UseBasicParsing -Headers @{ 'User-Agent' = 'cyberpunk-rdna2-launcher' }).Content
                        if ($txt -is [byte[]]) { $txt = [Text.Encoding]::UTF8.GetString($txt) }
                        foreach ($line in ([string]$txt -split "`n")) {
                            if ($line -match '^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
                                if ($Matches[2].Trim() -eq $Name) { $expected = $Matches[1].ToLowerInvariant(); break }
                            }
                        }
                    } catch { }
                }
                return (@{ Ok = $true; Actual = $actual; Expected = $expected } | ConvertTo-Json -Compress)
            } catch {
                return (@{ Ok = $false; Error = $_.Exception.Message } | ConvertTo-Json -Compress)
            }
        } -ArgumentList $url, $dest, $sha, $sumsUrl, $assetName
    } catch {
        $script:UpdDownloadBusy = $false
        Set-UpdateStatus 'upd_download_failed' @($_.Exception.Message)
        return
    }
    if ($script:UpdTimer) { $script:UpdTimer.Start() }
    Refresh-UpdateUi
    Set-UpdateStatus 'upd_downloading' @($assetName, '0', '0.0', (Format-Inv ([double]$script:UpdAssetSize / 1MB) 1))
    $script:UpdProgressText.Text = Format-Text (T 'upd_downloading') @($assetName, '0', '0.0', (Format-Inv ([double]$script:UpdAssetSize / 1MB) 1))
}

function Start-UpdateDownload {
    Start-ReleaseFileDownload 'package'
}

function Update-UpdateDownload {
    if (-not $script:UpdJob) {
        if ($script:UpdTimer) { $script:UpdTimer.Stop() }
        return
    }
    $job = $script:UpdJob
    $got = [int64]0
    if ($script:UpdActiveDest -and (Test-Path -LiteralPath $script:UpdActiveDest -PathType Leaf)) {
        try { $got = (Get-Item -LiteralPath $script:UpdActiveDest).Length } catch { }
    }
    $size = [int64]$script:UpdAssetSize
    $sizeMb = Format-Inv ([double]$size / 1MB) 1
    $state = [string]$job.State
    if ($state -eq 'Running' -or $state -eq 'NotStarted' -or $state -eq 'Waiting') {
        $pct = 0.0
        if ($size -gt 0) { $pct = [Math]::Min(99.0, $got * 100.0 / $size) }
        $script:UpdProgressText.Text = Format-Text (T 'upd_downloading') @($script:UpdAssetName, (Format-Inv $pct 0), (Format-Inv ([double]$got / 1MB) 1), $sizeMb)
        return
    }
    $resultText = ''
    try { $resultText = [string](Receive-Job -Job $job -ErrorAction SilentlyContinue | Select-Object -Last 1) } catch { }
    try { Remove-Job -Job $job -Force -ErrorAction SilentlyContinue } catch { }
    $script:UpdJob = $null
    if ($script:UpdTimer) { $script:UpdTimer.Stop() }
    $script:UpdDownloadBusy = $false
    $kind = [string]$script:UpdDownloadKind
    $obj = $null
    if ($resultText) { try { $obj = $resultText | ConvertFrom-Json } catch { $obj = $null } }
    $destName = [IO.Path]::GetFileName([string]$script:UpdActiveDest)
    if (-not $obj -or -not [bool](Get-ObjectProp $obj 'Ok' $false)) {
        $err = [string](Get-ObjectProp $obj 'Error' (T 'upd_download_unknown_error'))
        if ($kind -eq 'package') {
            $script:UpdDownloadedVerified = $false
            $script:UpdDownloadedSha = ''
            $script:UpdDownloadExpectedSha = ''
        }
        Set-UpdateStatus 'upd_download_failed' @($err)
        Add-Log (Format-Text (T 'log_update_failed') @($err))
        Refresh-UpdateUi
        $script:UpdProgressText.Text = Format-Text (T 'upd_download_failed') @($err)
        return
    }
    $actual = [string](Get-ObjectProp $obj 'Actual' '')
    $expected = [string](Get-ObjectProp $obj 'Expected' '')
    if ($expected) {
        if ($actual -eq $expected) {
            if ($kind -eq 'package') {
                $script:UpdDownloadedVerified = $true
                $script:UpdDownloadedSha = $actual
                $script:UpdDownloadExpectedSha = $expected
                Add-Log (Format-Text (T 'log_update_verified') @($destName, $actual))
            } else {
                Add-Log (Format-Text (T 'log_release_file_verified') @($destName, $actual))
            }
            Set-UpdateStatus 'upd_download_done' @($destName)
        } else {
            if ($kind -eq 'package') {
                $script:UpdDownloadedVerified = $false
                $script:UpdDownloadedSha = $actual
                $script:UpdDownloadExpectedSha = $expected
            }
            Set-UpdateStatus 'upd_download_mismatch' @($destName, $actual, $expected)
            Add-Log (Format-Text (T 'log_update_failed') @('sha256 mismatch'))
        }
    } else {
        if ($kind -eq 'package') {
            $script:UpdDownloadedVerified = $false
            $script:UpdDownloadedSha = $actual
            $script:UpdDownloadExpectedSha = ''
            Add-Log (Format-Text (T 'log_update_downloaded') @($destName))
        } else {
            Add-Log (Format-Text (T 'log_release_file_downloaded') @($destName))
        }
        Set-UpdateStatus 'upd_download_done_unverified' @($destName)
    }
    Refresh-UpdateUi
    $script:UpdProgressText.Text = Format-Text (T ([string]$script:UpdStatus.Key)) $script:UpdStatus.Args
}

function Start-UpdatedLauncher {
    $exe = Join-Path $script:BuildRoot 'cyberpunk-rdna2-launcher.exe'
    if (Test-Path -LiteralPath $exe -PathType Leaf) {
        Start-Process -FilePath $exe -WorkingDirectory $script:BuildRoot | Out-Null
        return
    }
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps -PathType Leaf)) { $ps = 'powershell.exe' }
    $scriptPath = Join-Path $script:BuildRoot 'cyberpunk-rdna2-launcher.ps1'
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) { throw 'Updated launcher script is missing.' }
    $arg = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $scriptPath + '" -Root "' + $script:BuildRoot + '"'
    Start-Process -FilePath $ps -ArgumentList $arg -WorkingDirectory $script:BuildRoot -WindowStyle Hidden | Out-Null
}

function Install-UpdateUi {
    if ($script:UpdInstallBusy) { return }
    if (-not [bool]$script:UpdDownloadedVerified -or [string]::IsNullOrWhiteSpace([string]$script:UpdDest) -or -not (Test-Path -LiteralPath ([string]$script:UpdDest) -PathType Leaf)) {
        Set-UpdateStatus 'upd_install_need_download'
        return
    }
    if ($script:Busy -or $script:ActiveProcess) {
        Set-UpdateStatus 'upd_install_busy'
        return
    }
    $running = Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue
    if ($running) {
        Set-UpdateStatus 'upd_install_busy'
        return
    }
    $script:UpdInstallBusy = $true
    Refresh-UpdateUi
    Set-UpdateStatus 'upd_installing'
    $script:UpdProgressText.Text = T 'upd_installing'
    $cur = Get-CurrentReleaseInfo $script:BuildRoot
    $expectedTag = ''
    if ($script:UpdRelease) { $expectedTag = [string]$script:UpdRelease.Tag }
    try {
        $res = Install-UpdateFromZip ([string]$script:UpdDest) $script:BuildRoot $script:StateDir ([string]$cur.Version) $expectedTag ([string]$script:UpdDownloadExpectedSha)
        $preDir = [string]$res.PreUpdateDir
        Add-Log (Format-Text (T 'log_update_installed') @($expectedTag, $preDir))
        Set-UpdateStatus 'upd_install_done' @($expectedTag)
        Refresh-UpdateUi
        $script:UpdProgressText.Text = Format-Text (T 'upd_install_done') @($expectedTag)
        try {
            Start-UpdatedLauncher
            $script:UpdInstallBusy = $false
            $script:Window.Close()
            return
        } catch {
            $script:UpdInstallBusy = $false
            Set-UpdateStatus 'upd_install_restart_failed' @($_.Exception.Message)
            Add-Log (Format-Text (T 'log_update_install_failed') @($_.Exception.Message))
            Refresh-UpdateUi
            $script:UpdProgressText.Text = Format-Text (T 'upd_install_restart_failed') @($_.Exception.Message)
            return
        }
    } catch {
        $script:UpdInstallBusy = $false
        $err = $_.Exception.Message
        Set-UpdateStatus 'upd_install_failed' @($err)
        Add-Log (Format-Text (T 'log_update_install_failed') @($err))
        Refresh-UpdateUi
        $script:UpdProgressText.Text = Format-Text (T 'upd_install_failed') @($err)
    }
}

function Get-FxSize {
    $w = 0.0
    $h = 0.0
    try { $w = [double]$script:BgCanvas.ActualWidth } catch { }
    try { $h = [double]$script:BgCanvas.ActualHeight } catch { }
    if ($w -le 0) { $w = 1360.0 }
    if ($h -le 0) { $h = 820.0 }
    return @($w, $h)
}

function Add-CanvasChild($Shape, [double]$X, [double]$Y, $Canvas) {
    [System.Windows.Controls.Canvas]::SetLeft($Shape, $X)
    [System.Windows.Controls.Canvas]::SetTop($Shape, $Y)
    $Canvas.Children.Add($Shape) | Out-Null
}

function Make-GlowEllipse([double]$Size, [string]$Hex, [double]$Alpha) {
    $glow = New-Object System.Windows.Shapes.Ellipse
    $glow.Width = $Size
    $glow.Height = $Size
    $rg = New-Object System.Windows.Media.RadialGradientBrush
    $rg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb([int]$Alpha, 255, 92, 214), 0.0))
    $rg.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(0, 92, 232, 255), 1.0))
    $glow.Fill = $rg
    $glow.IsHitTestVisible = $false
    return $glow
}

function Make-Ring([double]$Size, [string]$Hex, [double]$Dash, [double]$Thickness, [double]$Angle) {
    $ring = New-Object System.Windows.Shapes.Ellipse
    $ring.Width = $Size
    $ring.Height = $Size
    $ring.Stroke = New-HexBrush $Hex
    $ring.StrokeThickness = $Thickness
    if ($Dash -gt 0) {
        $dashes = New-Object System.Windows.Media.DoubleCollection
        $dashes.Add([double]$Dash) | Out-Null
        $dashes.Add([double]($Dash * 0.6)) | Out-Null
        $ring.StrokeDashArray = $dashes
    }
    $rot = New-Object System.Windows.Media.RotateTransform
    $rot.Angle = $Angle
    $ring.RenderTransform = $rot
    $ring.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)
    $ring.IsHitTestVisible = $false
    return $ring
}

function Make-PolyShape([string]$Points, [string]$Hex, [double]$Thickness, [double]$Angle) {
    $poly = New-Object System.Windows.Shapes.Polygon
    $ptColl = New-Object System.Windows.Media.PointCollection
    foreach ($pair in ($Points -split ' ')) {
        $xy = $pair -split ','
        $ptColl.Add([System.Windows.Point]::new([double]$xy[0], [double]$xy[1])) | Out-Null
    }
    $poly.Points = $ptColl
    $poly.Stroke = New-HexBrush $Hex
    $poly.StrokeThickness = $Thickness
    $poly.Fill = [System.Windows.Media.Brushes]::Transparent
    $rot = New-Object System.Windows.Media.RotateTransform
    $rot.Angle = $Angle
    $poly.RenderTransform = $rot
    $poly.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)
    $poly.IsHitTestVisible = $false
    return $poly
}

function Initialize-Background {
    $script:AnimTick = 0
    $script:ScanLines = New-Object System.Collections.Generic.List[object]
    $script:Particles = New-Object System.Collections.Generic.List[object]
    $script:Shards = New-Object System.Collections.Generic.List[object]
    $script:GridLines = New-Object System.Collections.Generic.List[object]
    $canvas = if ($script:FxCanvas) { $script:FxCanvas } else { $script:BgCanvas }
    try { if ($canvas -and $canvas.Children) { $canvas.Children.Clear() } } catch { }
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
    # Neon sun glow + rotating HUD rings behind the content.
    $glow = Make-GlowEllipse 620 '#FF5CD6' 132
    $script:SunGlow = $glow
    Add-CanvasChild $glow 780 -240 $canvas
    $ringA = Make-Ring 420 '#66FF2EA6' 4 1.4 0
    $script:RingA = $ringA
    Add-CanvasChild $ringA 880 60 $canvas
    $ringB = Make-Ring 300 '#735CE8FF' 3 1.2 0
    $script:RingB = $ringB
    Add-CanvasChild $ringB 940 120 $canvas
    $hex = Make-PolyShape '120,0 210,52 210,152 120,204 30,152 30,52' '#55FF2EA6' 1.2 0
    $script:HexShape = $hex
    Add-CanvasChild $hex 44 52 $canvas
    # Slow drifting angular shards.
    $rng = [System.Random]::new(2077)
    for ($i = 0; $i -lt 8; $i++) {
        $points = switch ($rng.Next(0, 3)) {
            0 { '0,14 12,0 24,14 12,28' }
            1 { '0,20 18,0 36,20 18,40' }
            2 { '0,18 14,0 28,18 14,36' }
        }
        $shape = Make-PolyShape $points '#667FEAFF' 1.0 0
        $item = @{
            Shape = $shape
            X = [double]($rng.Next(0, 1300))
            Y = [double]($rng.Next(60, 680))
            VX = ($rng.NextDouble() * 0.7 - 0.35)
            VY = ($rng.NextDouble() * 0.7 - 0.35)
            Rot = [double]($rng.Next(0, 360))
            RotSpeed = ($rng.NextDouble() * 0.8 - 0.4)
            Phase = $rng.NextDouble() * 6.28
        }
        Add-CanvasChild $shape ([double]$item.X) ([double]$item.Y) $canvas
        $script:Shards.Add($item)
    }
    # Soft particles rising through the window.
    for ($i = 0; $i -lt 34; $i++) {
        $dot = New-Object System.Windows.Shapes.Ellipse
        $side = $rng.Next(2, 5)
        $dot.Width = $side
        $dot.Height = $side
        $col = @('#CCFF2EA6', '#CC5CE8FF', '#CCFFE066', '#CCA85CFF')[$rng.Next(0, 4)]
        $dot.Fill = New-HexBrush $col
        $dot.IsHitTestVisible = $false
        $item = @{
            Shape = $dot
            X = [double]($rng.Next(10, 1320))
            Y = [double]($rng.Next(40, 760))
            VX = ($rng.NextDouble() * 0.6 - 0.3)
            VY = (0.5 + $rng.NextDouble() * 1.6)
            Phase = $rng.NextDouble() * 6.28
        }
        Add-CanvasChild $dot ([double]$item.X) ([double]$item.Y) $canvas
        $script:Particles.Add($item)
    }
    # Scanning lines + faint perspective floor.
    for ($i = 0; $i -lt 2; $i++) {
        $scan = New-Object System.Windows.Shapes.Rectangle
        $scan.Width = 220
        $scan.Height = 1.4
        $scan.Fill = New-HexBrush '#557FEAFF'
        $scan.IsHitTestVisible = $false
        $scan.Tag = -260.0 - ($i * 520.0)
        Add-CanvasChild $scan 0 ([double]$scan.Tag) $canvas
        $script:ScanLines.Add($scan)
    }
    for ($i = 0; $i -lt 14; $i++) {
        $line = New-Object System.Windows.Shapes.Line
        $line.Stroke = New-HexBrush '#1D5CE8FF'
        $line.StrokeThickness = 1
        $line.IsHitTestVisible = $false
        $line.Tag = [double]$i
        $canvas.Children.Add($line) | Out-Null
        $script:GridLines.Add($line)
    }
    $script:NeonLine = $null
    $script:AnimTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:AnimTimer.Interval = [TimeSpan]::FromMilliseconds(33)
    $script:AnimTimer.Add_Tick({ Update-BackgroundAnimation })
    $script:AnimTimer.Start()
}

function Update-BackgroundAnimation {
    $script:AnimTick++
    $phase = $script:AnimTick * 0.045
    $size = Get-FxSize
    $w = [double]$size[0]
    $h = [double]$size[1]
    if ($script:SunGlow) {
        $x = $w * 0.80 - ($script:SunGlow.Width / 2.0)
        $y = $h * 0.08 - ($script:SunGlow.Height / 2.0)
        [System.Windows.Controls.Canvas]::SetLeft($script:SunGlow, $x)
        [System.Windows.Controls.Canvas]::SetTop($script:SunGlow, $y)
        $script:SunGlow.Opacity = 0.24 + 0.12 * (1.0 + [Math]::Sin($phase * 0.6)) / 2.0
    }
    if ($script:RingA) {
        $rot = [System.Windows.Media.RotateTransform]$script:RingA.RenderTransform
        $rot.Angle = ($script:AnimTick * 0.35) % 360.0
        [System.Windows.Controls.Canvas]::SetLeft($script:RingA, $w * 0.78 - ($script:RingA.Width / 2.0))
        [System.Windows.Controls.Canvas]::SetTop($script:RingA, $h * 0.06 - ($script:RingA.Height / 2.0))
        $script:RingA.Opacity = 0.35 + 0.18 * (1.0 + [Math]::Sin($phase * 0.8)) / 2.0
    }
    if ($script:RingB) {
        $rot = [System.Windows.Media.RotateTransform]$script:RingB.RenderTransform
        $rot.Angle = 360.0 - (($script:AnimTick * 0.6) % 360.0)
        [System.Windows.Controls.Canvas]::SetLeft($script:RingB, $w * 0.78 - ($script:RingB.Width / 2.0))
        [System.Windows.Controls.Canvas]::SetTop($script:RingB, $h * 0.10 - ($script:RingB.Height / 2.0))
        $script:RingB.Opacity = 0.28 + 0.14 * (1.0 + [Math]::Sin($phase * 1.1 + 1.1)) / 2.0
    }
    if ($script:HexShape) {
        $rot = [System.Windows.Media.RotateTransform]$script:HexShape.RenderTransform
        $rot.Angle = 360.0 - (($script:AnimTick * 0.22) % 360.0)
        [System.Windows.Controls.Canvas]::SetLeft($script:HexShape, $w * 0.05 - 30.0)
        [System.Windows.Controls.Canvas]::SetTop($script:HexShape, $h * 0.05 - 30.0)
        $script:HexShape.Opacity = 0.35 + 0.2 * (1.0 + [Math]::Sin($phase * 0.9 + 2.2)) / 2.0
    }
    foreach ($item in $script:Shards) {
        $item.X += $item.VX
        $item.Y += $item.VY
        if ($item.X -lt -60) { $item.X = $w + 40 } elseif ($item.X -gt $w + 60) { $item.X = -40 }
        if ($item.Y -lt -60) { $item.Y = $h + 40 } elseif ($item.Y -gt $h + 60) { $item.Y = -40 }
        $item.Rot += $item.RotSpeed
        $rot = [System.Windows.Media.RotateTransform]$item.Shape.RenderTransform
        $rot.Angle = $item.Rot % 360.0
        [System.Windows.Controls.Canvas]::SetLeft($item.Shape, $item.X)
        [System.Windows.Controls.Canvas]::SetTop($item.Shape, $item.Y)
        $item.Shape.Opacity = 0.18 + 0.22 * (1.0 + [Math]::Sin($phase + $item.Phase)) / 2.0
    }
    foreach ($p in $script:Particles) {
        $p.X += $p.VX
        $p.Y -= $p.VY
        if ($p.Y -lt -12) { $p.Y = $h + 10; $p.X = Get-Random -Minimum 10 -Maximum ([int]([Math]::Max(20, $w - 20))) }
        if ($p.X -lt -12) { $p.X = $w + 10 } elseif ($p.X -gt $w + 12) { $p.X = -10 }
        [System.Windows.Controls.Canvas]::SetLeft($p.Shape, $p.X)
        [System.Windows.Controls.Canvas]::SetTop($p.Shape, $p.Y)
        $p.Shape.Opacity = 0.22 + 0.38 * (1.0 + [Math]::Abs([Math]::Sin($phase + $p.Phase))) / 2.0
    }
    foreach ($scan in $script:ScanLines) {
        $y = [double]$scan.Tag + 2.4
        if ($y -gt ($h + 40)) { $y = -40.0 }
        $scan.Tag = $y
        [System.Windows.Controls.Canvas]::SetLeft($scan, ($w - $scan.Width) * ((1.0 + [Math]::Sin($phase * 0.4)) / 2.0))
        [System.Windows.Controls.Canvas]::SetTop($scan, $y)
        $scan.Opacity = 0.22 + 0.24 * (1.0 + [Math]::Sin($phase * 1.4)) / 2.0
    }
    foreach ($line in $script:GridLines) {
        $i = [int]$line.Tag
        $x1 = 0.0
        $x2 = $w
        $y = $h * 0.62 + ($i + ($script:AnimTick * 0.08 % 1.0)) * ($h * 0.055)
        if ($y -gt $h) { $y = $h * 0.62 }
        $line.X1 = $x1
        $line.Y1 = $y
        $line.X2 = $x2
        $line.Y2 = $y
        $line.Opacity = 0.10 + 0.10 * (1.0 + [Math]::Sin($phase + $i * 0.4)) / 2.0
    }
}

function Set-Busy([bool]$Busy) {
    $script:Busy = $Busy
    foreach ($ctrl in @($script:ApplyBtn, $script:PrepareBtn, $script:RunBtn, $script:BackupBtn, $script:RestoreBtn, $script:DetectBtn, $script:BrowseBtn,
        $script:PresetSeriesSBtn, $script:PresetPS5Btn, $script:PresetPS5ProBtn, $script:BackupPrevBtn, $script:BackupNextBtn,
        $script:BenchStartBtn, $script:BenchDurPrevBtn, $script:BenchDurNextBtn, $script:BenchScenePrevBtn, $script:BenchSceneNextBtn,
        $script:BenchRunsPrevBtn, $script:BenchRunsNextBtn, $script:BenchPrevABtn, $script:BenchNextABtn, $script:BenchPrevBBtn, $script:BenchNextBBtn,
        $script:RecCreateBtn, $script:RecRestoreBtn, $script:RecPrevBtn, $script:RecNextBtn, $script:RecAutoPrevBtn, $script:RecAutoNextBtn, $script:RecScanBtn, $script:RecSaveHealthyBtn, $script:RecRollbackBtn)) {
        $ctrl.IsEnabled = -not $Busy
    }
    foreach ($nav in @($script:NavMainBtn, $script:NavAdvancedBtn, $script:NavBenchBtn, $script:NavRecoveryBtn, $script:NavUpdateBtn)) {
        $nav.IsEnabled = $true
    }
    if (-not $Busy) {
        $script:RestoreBtn.IsEnabled = ($script:Backups.Count -gt 0)
        Refresh-BenchmarkUi
        Refresh-RecoveryUi
    } else {
        $script:BenchApplyRecBtn.IsEnabled = $false
    }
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
        return $false
    }
    if (-not (Test-GameFolder $script:GameDir)) {
        Set-Status (T 'status_no_game')
        Add-Log (T 'status_no_game')
        return $false
    }
    if ($Mode -eq 'run' -or $Mode -eq 'benchmark') {
        $running = Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue
        if ($running) {
            Set-Status (T 'status_game_running')
            Add-Log (T 'status_game_running')
            return $false
        }
    }
    $isPrepare = ($Mode -eq 'prepare')
    $isBench = ($Mode -eq 'benchmark')
    $tool = if ($isPrepare) { 'PREPARE_AMD.ps1' } else { 'PLAY_AMD.ps1' }
    $scriptPath = Join-Path $script:BuildRoot ('scripts\' + $tool)
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        $msg = ((T 'status_error') -f ("Missing script: " + $scriptPath))
        Set-Status $msg
        Add-Log $msg
        return $false
    }
    $logKey = if ($isPrepare) { 'log_prepare' } elseif ($isBench) { 'log_benchmark_launch' } else { 'log_run' }
    $statusKey = if ($isPrepare) { 'status_prepare_started' } elseif ($isBench) { 'status_benchmark_launching' } else { 'status_run_started' }
    Add-Log (T $logKey)
    Set-Status (T $statusKey)
    $pwsh = Ensure-PwshPath $script:BuildRoot
    if (-not $pwsh) {
        Set-Status (T 'status_pwsh_missing')
        Add-Log (T 'status_pwsh_missing')
        return $false
    }
    $logDir = Join-Path $script:StateDir 'logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $out = Join-Path $logDir ($Mode + '-' + $stamp + '.out.log')
    $err = Join-Path $logDir ($Mode + '-' + $stamp + '.err.log')
    $arg = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $scriptPath + '" -GameDirectory "' + $script:GameDir.TrimEnd('\') + '"'
    try {
        $proc = Start-Process -FilePath $pwsh -ArgumentList $arg -WorkingDirectory $script:BuildRoot -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
    } catch {
        $msg = ((T 'status_prepare_failed') + ' ' + $_.Exception.Message)
        Set-Status $msg
        Add-Log $msg
        return $false
    }
    $script:ActiveProcess = $proc
    $script:ActiveMode = $Mode
    $script:ActiveStartedAt = Get-Date
    $script:AutoMinimized = $false
    $script:OutOffset = 0
    $script:ErrOffset = 0
    $script:ActiveOut = $out
    $script:ActiveErr = $err
    Set-Busy $true
    $script:ProcTimer.Start()
    return $true
}

function Get-PlayStatusKey([string]$Line) {
    # PLAY_AMD.ps1's native shader preparation lines (ENV_AMD.ps1 Invoke-BogdyAutoPrepare) shown as launcher statuses.
    if ($Line -match '^Shaders:\s*(.+)$') {
        $msg = $Matches[1].Trim()
        if ($msg -match '^(preparation finished|prepared for this start|cache is ready)') { return 'status_shaders_ready' }
        if ($msg -match '^preparation exited') { return 'status_shaders_failed' }
        if ($msg -match '^(preparing|still preparing)') { return 'status_shaders_preparing' }
    }
    return ''
}

function Update-ProcessWatch {
    if (-not $script:ActiveProcess) { $script:ProcTimer.Stop(); return }
    $txt = Read-NewProcessText $script:ActiveOut 'out'
    if ($txt) {
        Add-Log $txt
        foreach ($line in ($txt -split "\r?\n")) {
            $statusKey = Get-PlayStatusKey $line
            if ($statusKey) { Set-Status (T $statusKey) }
        }
    }
    $errTxt = Read-NewProcessText $script:ActiveErr 'err'
    if ($errTxt) { Add-Log $errTxt }
    if (-not $script:ActiveProcess.HasExited) {
        # The launcher stays visible while the shaders are prepared and minimizes once the engine/game process is up.
        if (-not $script:AutoMinimized -and ($script:ActiveMode -eq 'run' -or $script:ActiveMode -eq 'benchmark')) {
            $game = Get-Process -Name 'victory-amd', 'game_scarlett_master' -ErrorAction SilentlyContinue
            if ($game) {
                $script:AutoMinimized = $true
                try { $script:Window.WindowState = [System.Windows.WindowState]::Minimized } catch { }
            }
        }
        return
    }
    $code = $script:ActiveProcess.ExitCode
    $txt = Read-NewProcessText $script:ActiveOut 'out'
    if ($txt) { Add-Log $txt }
    $errTxt = Read-NewProcessText $script:ActiveErr 'err'
    if ($errTxt) { Add-Log $errTxt }
    $mode = $script:ActiveMode
    $startedAt = $script:ActiveStartedAt
    $wasAutoClosing = ($mode -eq 'benchmark' -and [bool]$script:BenchBatch.AutoClosing)
    $script:AutoMinimized = $false
    $script:ActiveProcess = $null
    $script:ActiveMode = ''
    $script:ActiveStartedAt = $null
    $script:ProcTimer.Stop()
    Add-Log ((T 'log_process_exit') -f $code)
    if ($mode -eq 'benchmark') {
        try { Complete-Benchmark $code } catch { Add-Log (Format-Text (T 'status_error') @($_.Exception.Message)) }
    }
    if ($mode -eq 'prepare') { Set-Status ((T 'status_prepare_done') -f $code) }
    elseif ($mode -eq 'run') { Set-Status ((T 'status_run_done') -f $code) }
    $keepBusy = ($mode -eq 'benchmark' -and [bool]$script:BenchBatch.Active -and [bool]$script:BenchBatch.PendingNext)
    if ($mode -eq 'run' -or $mode -eq 'benchmark') {
        $since = if ($startedAt) { $startedAt.AddSeconds(-1) } else { (Get-Date).AddMinutes(-10) }
        $scanExit = $code
        if ($wasAutoClosing) { $scanExit = $null }
        $found = $null
        try { $found = Scan-CrashUi $since $scanExit $true } catch { }
        if ($found) {
            Set-Status (Format-Text (T 'status_crash_report') @([string]$script:LastReport))
        } elseif ($mode -eq 'benchmark') {
            if ($script:BenchProgressText.Text) { Set-Status $script:BenchProgressText.Text }
            else { Set-Status ((T 'status_run_done') -f $code) }
        }
        if ($keepBusy) {
            if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() }
            if ($script:BenchNextTimer) { $script:BenchNextTimer.Start() }
            if (-not $found) {
                if ($script:BenchProgressText.Text) { Set-Status $script:BenchProgressText.Text }
            }
            return
        }
    }
    Set-Busy $false
    if ($mode -eq 'run') {
        if (Start-BackgroundMaintenance) {
            try { Append-LauncherLog 'maintenance started after game exit' } catch { }
        }
    }
    if (($mode -eq 'run' -or $mode -eq 'benchmark') -and $script:Window.WindowState -eq [System.Windows.WindowState]::Minimized) {
        $script:Window.WindowState = [System.Windows.WindowState]::Normal
        $script:Window.Activate() | Out-Null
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

function Start-BackgroundMaintenance {
    if ($script:MaintenanceProc) {
        try {
            if (-not $script:MaintenanceProc.HasExited) { return $false }
        } catch { }
        $script:MaintenanceProc = $null
    }
    try {
        $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path -LiteralPath $psExe -PathType Leaf)) { $psExe = 'powershell.exe' }
        $ps1 = Join-Path $PSScriptRoot 'cyberpunk-rdna2-launcher.ps1'
        if (-not (Test-Path -LiteralPath $ps1 -PathType Leaf)) { return $false }
        $rootArg = [string]$script:BuildRoot
        if ($rootArg.EndsWith('\')) { $rootArg = $rootArg + '\' }
        $argLine = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $ps1 + '" -Root "' + $rootArg + '" -Maintenance'
        $script:MaintenanceProc = Start-Process -FilePath $psExe -ArgumentList $argLine -WorkingDirectory $script:BuildRoot -WindowStyle Hidden -PassThru
        return $true
    } catch {
        try { Append-LauncherLog ('WARN maintenance start: ' + $_.Exception.Message) } catch { }
        return $false
    }
}

function Initialize-Ui {
    try { Append-LauncherLog 'startup: initialize-ui' } catch { }
    try {
        $wa = [System.Windows.SystemParameters]::WorkArea
        $w = [Math]::Min([double]$script:Window.Width, [double]$wa.Width - 24.0)
        $h = [Math]::Min([double]$script:Window.Height, [double]$wa.Height - 24.0)
        $w = [Math]::Max([double]$script:Window.MinWidth, $w)
        $h = [Math]::Max([double]$script:Window.MinHeight, $h)
        $script:Window.Width = $w
        $script:Window.Height = $h
        $script:Window.WindowStartupLocation = [System.Windows.WindowStartupLocation]::Manual
        $script:Window.Left = [Math]::Max(0.0, $wa.Left + (($wa.Width - $w) / 2.0))
        $script:Window.Top = [Math]::Max(0.0, $wa.Top + (($wa.Height - $h) / 2.0))
        $script:Window.ShowActivated = $true
        $script:Window.ShowInTaskbar = $true
    } catch { }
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
    $script:BenchTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(1000)
    $script:BenchTimer.Add_Tick({ Update-BenchmarkTimer })
    $script:BenchCloseTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:BenchCloseTimer.Interval = [TimeSpan]::FromMilliseconds(1000)
    $script:BenchCloseTimer.Add_Tick({ Update-BenchCloseTimer })
    $script:BenchNextTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:BenchNextTimer.Interval = [TimeSpan]::FromMilliseconds(2000)
    $script:BenchNextTimer.Add_Tick({ Start-BenchNextRunFromBatch })
    $script:UpdTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:UpdTimer.Interval = [TimeSpan]::FromMilliseconds(600)
    $script:UpdTimer.Add_Tick({ Update-UpdateDownload })

    $script:TitleBrandPanel.Add_MouseLeftButtonDown({ param($s, $e) if ($e.ButtonState -eq [System.Windows.Input.MouseButtonState]::Pressed) { try { if ($e.ClickCount -eq 2) { if ($script:Window.WindowState -eq [System.Windows.WindowState]::Maximized) { $script:Window.WindowState = [System.Windows.WindowState]::Normal } else { $script:Window.WindowState = [System.Windows.WindowState]::Maximized } } else { $script:Window.DragMove() } } catch { } } })
    $script:MinBtn.Add_Click({ $script:Window.WindowState = [System.Windows.WindowState]::Minimized })
    $script:CloseBtn.Add_Click({ $script:Window.Close() })
    $script:LangEnBtn.Add_Click({ Update-Language 'en' })
    $script:LangFaBtn.Add_Click({ Update-Language 'fa' })
    $script:Window.Add_SizeChanged({ param($s, $e) try { if ($script:AnimTimer) { $script:AnimTimer.Stop(); $script:AnimTimer.Start() } } catch { } })
    $script:NavMainBtn.Add_Click({ Set-Panel 'main' })
    $script:NavAdvancedBtn.Add_Click({ Set-Panel 'advanced' })
    $script:NavBenchBtn.Add_Click({ Set-Panel 'benchmark' })
    $script:NavRecoveryBtn.Add_Click({ Set-Panel 'recovery' })
    $script:NavUpdateBtn.Add_Click({ Set-Panel 'update' })
    try { $script:AdvCategoryList.Add_SelectionChanged({ $script:AdvCategoryIndex = [Math]::Max(0, $script:AdvCategoryList.SelectedIndex); Update-AdvCategory }) } catch { }
    try { $script:AdvFilterBox.Add_TextChanged({ Update-AdvCategory }) } catch { }
    try { $script:AdvFilterClearBtn.Add_Click({ $script:AdvFilterBox.Clear(); $script:AdvFilterBox.Focus(); Update-AdvCategory }) } catch { }
    $script:MaxBtn.Add_Click({ try { if ($script:Window.WindowState -eq [System.Windows.WindowState]::Maximized) { $script:Window.WindowState = [System.Windows.WindowState]::Normal } else { $script:Window.WindowState = [System.Windows.WindowState]::Maximized } } catch { } })
    try { $script:Window.Add_MouseLeftButtonUp({ try { $script:Window.Activate() | Out-Null } catch { } }) } catch { }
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
    $script:BenchDurPrevBtn.Add_Click({
        $script:BenchDurationIndex = ($script:BenchDurationIndex - 1 + $script:BenchDurations.Count) % $script:BenchDurations.Count
        Refresh-BenchmarkUi
    })
    $script:BenchDurNextBtn.Add_Click({
        $script:BenchDurationIndex = ($script:BenchDurationIndex + 1) % $script:BenchDurations.Count
        Refresh-BenchmarkUi
    })
    $script:BenchScenePrevBtn.Add_Click({
        $script:BenchSceneIndex = ($script:BenchSceneIndex - 1 + $script:BenchScenes.Count) % $script:BenchScenes.Count
        Refresh-BenchmarkUi
    })
    $script:BenchSceneNextBtn.Add_Click({
        $script:BenchSceneIndex = ($script:BenchSceneIndex + 1) % $script:BenchScenes.Count
        Refresh-BenchmarkUi
    })
    $script:BenchRunsPrevBtn.Add_Click({
        $script:BenchRunsIndex = ($script:BenchRunsIndex - 1 + $script:BenchRunChoices.Count) % $script:BenchRunChoices.Count
        Refresh-BenchmarkUi
    })
    $script:BenchRunsNextBtn.Add_Click({
        $script:BenchRunsIndex = ($script:BenchRunsIndex + 1) % $script:BenchRunChoices.Count
        Refresh-BenchmarkUi
    })
    $script:BenchStartBtn.Add_Click({ Start-Benchmark })
    $script:BenchApplyRecBtn.Add_Click({
        if ($script:Busy -and -not [bool]$script:Bench.Finalized) { return }
        $preset = [string]$script:BenchRec.Preset
        if (-not $preset -or -not $script:Presets.Contains($preset)) { return }
        Apply-Preset $preset
        Refresh-BenchmarkUi
        Set-Status (Format-Text (T 'bench_status_applied') @((T $script:Presets[$preset].LabelKey)))
    })
    $script:BenchPrevABtn.Add_Click({ Move-BenchSelection 'A' -1 })
    $script:BenchNextABtn.Add_Click({ Move-BenchSelection 'A' 1 })
    $script:BenchPrevBBtn.Add_Click({ Move-BenchSelection 'B' -1 })
    $script:BenchNextBBtn.Add_Click({ Move-BenchSelection 'B' 1 })
    $script:RecPrevBtn.Add_Click({
        if ($script:RecBackups.Count -gt 0) {
            $script:RecIndex = ($script:RecIndex - 1 + $script:RecBackups.Count) % $script:RecBackups.Count
            Refresh-RecoveryUi
        }
    })
    $script:RecNextBtn.Add_Click({
        if ($script:RecBackups.Count -gt 0) {
            $script:RecIndex = ($script:RecIndex + 1) % $script:RecBackups.Count
            Refresh-RecoveryUi
        }
    })
    $script:RecCreateBtn.Add_Click({ New-RecoveryBackupUi })
    $script:RecRestoreBtn.Add_Click({ Restore-RecoveryBackupUi })
    $script:RecOpenFolderBtn.Add_Click({
        try { Open-FolderPath (Join-Path $script:StateDir 'recovery\backups') }
        catch { $m = Format-Text (T 'status_error') @($_.Exception.Message); $script:RecStatusText.Text = $m; Set-Status $m }
    })
    $script:RecAutoPrevBtn.Add_Click({ Step-AutoBackupInterval -1 })
    $script:RecAutoNextBtn.Add_Click({ Step-AutoBackupInterval 1 })
    $script:RecScanBtn.Add_Click({ $null = Scan-CrashUi ([datetime]::MinValue) $null $false })
    $script:RecOpenReportBtn.Add_Click({
        try { Open-FolderPath (Join-Path $script:StateDir 'recovery\reports') }
        catch { $m = Format-Text (T 'status_error') @($_.Exception.Message); $script:RecStatusText.Text = $m; Set-Status $m }
    })
    $script:RecSaveHealthyBtn.Add_Click({ Save-HealthyUi })
    $script:RecRollbackBtn.Add_Click({ Rollback-HealthyUi })
    $script:UpdCheckBtn.Add_Click({ Check-Updates })
    $script:UpdDownloadBtn.Add_Click({ Start-UpdateDownload })
    $script:UpdDownloadSourceBtn.Add_Click({ Start-ReleaseFileDownload 'source' })
    $script:UpdDownloadLauncherBtn.Add_Click({ Start-ReleaseFileDownload 'launcher' })
    $script:UpdDownloadSumsBtn.Add_Click({ Start-ReleaseFileDownload 'sums' })
    $script:UpdInstallBtn.Add_Click({ Install-UpdateUi })
    $script:UpdOpenReleaseBtn.Add_Click({
        if (-not $script:UpdRelease) { Set-UpdateStatus 'upd_need_check'; return }
        try { Start-Process -FilePath ([string]$script:UpdRelease.HtmlUrl) | Out-Null }
        catch { Set-UpdateStatus 'upd_status_error' @($_.Exception.Message) }
    })
    $script:UpdOpenFolderBtn.Add_Click({
        try { Open-FolderPath (Join-Path $script:StateDir 'updates') }
        catch { Set-UpdateStatus 'upd_status_error' @($_.Exception.Message) }
    })
    $script:Window.Add_Closing({
        try { if ($script:AnimTimer) { $script:AnimTimer.Stop() } } catch { }
        try { if ($script:ProcTimer) { $script:ProcTimer.Stop() } } catch { }
        try { if ($script:BenchTimer) { $script:BenchTimer.Stop() } } catch { }
        try { if ($script:BenchCloseTimer) { $script:BenchCloseTimer.Stop() } } catch { }
        try { if ($script:BenchNextTimer) { $script:BenchNextTimer.Stop() } } catch { }
        try { if ($script:UpdTimer) { $script:UpdTimer.Stop() } } catch { }
        try { if ($script:StartupTimer) { $script:StartupTimer.Stop() } } catch { }
        try {
            if ($script:UpdJob) {
                Stop-Job -Job $script:UpdJob -ErrorAction SilentlyContinue
                Remove-Job -Job $script:UpdJob -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    })
    $script:Window.Add_Closed({
        try { Append-LauncherLog 'startup: window-closed' } catch { }
    })
    $script:Window.Add_Loaded({
        try {
            Append-LauncherLog 'startup: loaded'
            $loadedSteps = @(
                @{ Step = 'ui-settings'; Block = { Load-UiFromSettings } },
                @{ Step = 'ui-language'; Block = { Update-LanguageUi } },
                @{ Step = 'ui-game-path'; Block = { Refresh-GamePath } },
                @{ Step = 'ui-backups'; Block = { Refresh-Backups } },
                @{ Step = 'ui-theme'; Block = { $themeState = Initialize-CyberTheme $script:BuildRoot; Add-Log (T 'log_launcher_started'); Add-Log ((T 'log_settings_path') -f $script:SettingsPath); if ($script:GameDir) { Add-Log ((T 'log_game_folder') -f $script:GameDir); if ($themeState -eq 'applied') { Add-Log (T 'status_theme_applied') } elseif ($themeState -eq 'kept') { Add-Log (T 'status_theme_exists') } } } }
            )
            foreach ($step in $loadedSteps) {
                try { & $step.Block } catch {
                    Append-LauncherLog ('ERROR ' + [string]$step.Step + ': ' + $_.Exception.Message + ' | ' + $_.ScriptStackTrace)
                }
            }
            try { Set-Panel 'main' } catch { Append-LauncherLog ('ERROR panel: ' + $_.Exception.Message) }
            try { Refresh-BenchmarkUi } catch { Append-LauncherLog ('ERROR bench ui: ' + $_.Exception.Message) }
            try { Refresh-RecoveryUi } catch { Append-LauncherLog ('ERROR rec ui: ' + $_.Exception.Message) }
            try { Refresh-UpdateUi } catch { Append-LauncherLog ('ERROR upd ui: ' + $_.Exception.Message) }
            try { Update-AdvCategory } catch { Append-LauncherLog ('ERROR adv category: ' + $_.Exception.Message) }
            try { Set-Status (T 'status_ready') } catch { }
            try {
                $script:Window.ShowInTaskbar = $true
                $script:Window.ShowActivated = $true
                $script:Window.WindowState = [System.Windows.WindowState]::Normal
                $script:Window.Activate() | Out-Null
                $script:Window.Focus() | Out-Null
                $script:Window.Topmost = $true
                $script:Window.Topmost = $false
            } catch { }
            Append-LauncherLog ('startup: window-ready size=' + [string]$script:Window.ActualWidth + 'x' + [string]$script:Window.ActualHeight + ' state=' + [string]$script:Window.WindowState)
            $script:StartupTimer = New-Object System.Windows.Threading.DispatcherTimer
            $script:StartupTimer.Interval = [TimeSpan]::FromMilliseconds(800)
            $script:StartupTimer.Add_Tick({
                try {
                    if (-not $script:MaintenanceProc) {
                        Append-LauncherLog 'startup: background-tasks-started'
                        if (Start-BackgroundMaintenance) { return }
                        try { $script:StartupTimer.Stop() } catch { }
                        Append-LauncherLog 'startup: background-tasks-start-failed'
                        return
                    }
                    $done = $false
                    try { $done = [bool]$script:MaintenanceProc.HasExited } catch { $done = $true }
                    if (-not $done) { return }
                    $script:MaintenanceProc = $null
                    try { $script:StartupTimer.Stop() } catch { }
                    Append-LauncherLog 'startup: background-tasks-done'
                    try { Refresh-RecoveryUi } catch { }
                    try { Refresh-BenchmarkUi } catch { }
                } catch {
                    try { Append-LauncherLog ('WARN startup timer: ' + $_.Exception.Message) } catch { }
                    try { $script:StartupTimer.Stop() } catch { }
                }
            })
            $script:StartupTimer.Start()
        } catch {
            $loadedErr = [string]$_.Exception.Message
            $loadedStack = ''
            try { $loadedStack = [string]$_.ScriptStackTrace } catch { }
            try { Append-LauncherLog ('ERROR loaded: ' + $loadedErr + ' | ' + $loadedStack) } catch { }
            try { [System.Windows.MessageBox]::Show('cyberpunk-rdna2 Launcher error (loaded): ' + $loadedErr, 'cyberpunk-rdna2 Launcher', 'OK', 'Error') | Out-Null } catch { }
        }
    })
    try { Append-LauncherLog 'startup: initialize-ui-done' } catch { }
}

try {
    Initialize-Ui
    try { Append-LauncherLog 'startup: show-dialog' } catch { }
    $script:Window.ShowDialog() | Out-Null
    try { Append-LauncherLog 'startup: dialog-returned' } catch { }
} catch {
    $msg = [string]$_.Exception.Message
    $line = 0
    $stack = ''
    try { $line = [int]$_.InvocationInfo.ScriptLineNumber } catch { }
    try { $stack = [string]$_.ScriptStackTrace } catch { }
    try { Append-LauncherLog ('FATAL (line ' + [string]$line + '): ' + $msg + ' | ' + $stack) } catch { }
    try { [System.Windows.MessageBox]::Show('cyberpunk-rdna2 Launcher error: ' + $msg + ' (line ' + [string]$line + ')', 'cyberpunk-rdna2 Launcher', 'OK', 'Error') | Out-Null } catch { }
    Write-Error $msg
    exit 1
}
