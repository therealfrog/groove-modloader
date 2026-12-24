# Shared by install.ps1 and uninstall.ps1: finding the game's folder.
$ErrorActionPreference = 'Stop'
$MarkStart = '; >>> Groove Mod Loader (Uninstall.bat removes this block)'
$MarkEnd = '; <<< Groove Mod Loader'

function Test-GrooveFolder([string]$dir) {
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { return $false }
    $proj = Join-Path $dir 'project.godot'
    if ((Test-Path -LiteralPath $proj) -and (Select-String -LiteralPath $proj -Pattern 'config/name="Groove"' -SimpleMatch -Quiet)) { return $true }
    # An exported game: Groove*.exe with its .pck beside it (or the pck inside the exe).
    $exe = Get-ChildItem -LiteralPath $dir -Filter 'Groove*.exe' -File -ErrorAction SilentlyContinue | Select-Object -First 1
    return [bool]$exe
}

function Find-GrooveFolder([string]$given, [string]$purpose) {
    if ($given) {
        $given = (Resolve-Path -LiteralPath $given).Path
        if (Test-GrooveFolder $given) { return $given }
        throw "That folder does not look like Groove (no Groove .exe or project.godot): $given"
    }
    # Unzipped straight into the game folder?
    $parent = Split-Path -Parent $PSScriptRoot
    foreach ($d in @($parent, (Split-Path -Parent $parent))) {
        if (Test-GrooveFolder $d) { return $d }
    }
    # Where the game's own installer put it.
    $known = @()
    foreach ($key in @('HKCU:/Software/Groove', 'HKCU:/Software/Microsoft/Windows/CurrentVersion/Uninstall/Groove')) {
        $p = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if ($p) { $known += @($p.InstallDir, $p.InstallLocation) }
    }
    $known += (Join-Path $env:LOCALAPPDATA 'Programs/Groove')
    foreach ($d in $known) {
        if ($d -and (Test-GrooveFolder $d)) { return (Resolve-Path -LiteralPath $d).Path }
    }
    # Ask: a folder picker.
    Add-Type -AssemblyName System.Windows.Forms
    while ($true) {
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = "Pick the Groove game folder (the one with Groove.exe) to $purpose"
        $dlg.ShowNewFolderButton = $false
        if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { throw 'Cancelled: no folder picked.' }
        if (Test-GrooveFolder $dlg.SelectedPath) { return $dlg.SelectedPath }
        [System.Windows.Forms.MessageBox]::Show("That folder has no Groove .exe in it. Pick the folder Groove is installed in.", 'Groove Mod Loader') | Out-Null
    }
}

function Ask-YesNo([string]$question, [bool]$default) {
    $hint = if ($default) { '[Y/n]' } else { '[y/N]' }
    $a = Read-Host "$question $hint"
    if (-not $a) { return $default }
    return $a.Trim().ToLower().StartsWith('y')
}

function Write-Utf8([string]$path, [string]$text) {
    [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

# override.cfg without our block (and without the blank line before it).
function Remove-OurBlock([string]$text) {
    $pattern = '(\r?\n)?' + [regex]::Escape($MarkStart) + '[\s\S]*?' + [regex]::Escape($MarkEnd) + '\r?\n?'
    return [regex]::Replace($text, $pattern, '')
}

# A mod's id and version, from the text of its settings.json (or $null).
function Get-ModInfo([string]$text) {
    if ($text -notmatch '"id"\s*:\s*"([^"]*)"') { return $null }
    $id = $Matches[1]
    $version = if ($text -match '"version"\s*:\s*"([^"]*)"') { $Matches[1] } else { '' }
    return @{ Id = $id; Version = $version }
}

function Get-ZipModInfo([string]$path) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = $null
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($path)
        $entry = $zip.Entries | Where-Object { $_.Name -eq 'settings.json' } | Select-Object -First 1
        if (-not $entry) { return $null }
        $reader = New-Object System.IO.StreamReader($entry.Open())
        try { return Get-ModInfo $reader.ReadToEnd() } finally { $reader.Dispose() }
    } catch { return $null } finally { if ($zip) { $zip.Dispose() } }
}

function Test-Newer([string]$a, [string]$b) {   # is version a newer than b?
    $x = $a.Split('.'); $y = $b.Split('.')
    for ($i = 0; $i -lt [Math]::Max($x.Count, $y.Count); $i++) {
        $m = 0; $n = 0
        if ($i -lt $x.Count) { [void][int]::TryParse($x[$i], [ref]$m) }
        if ($i -lt $y.Count) { [void][int]::TryParse($y[$i], [ref]$n) }
        if ($m -ne $n) { return $m -gt $n }
    }
    return $false
}
