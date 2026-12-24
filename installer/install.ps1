# Groove Mod Loader installer. Double-click Install.bat, or:
#   install.ps1 [-GameDir <folder>] [-Yes]
param([string]$GameDir, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')
$root = Split-Path -Parent $PSScriptRoot
$version = (Select-String -LiteralPath (Join-Path $root 'modloader\mod_loader.gd') -Pattern 'const VERSION := "([^"]+)"').Matches[0].Groups[1].Value

Write-Host ''
Write-Host "  Groove Mod Loader $version - installer" -ForegroundColor Cyan
Write-Host '  Adds a Mods button to Groove. Changes no game file; Uninstall.bat removes it all.'
Write-Host ''
try {
    $game = Find-GrooveFolder $GameDir 'install the mod loader'
    Write-Host "  Game folder: $game"

    # 1. The loader's scripts, in <game>\modloader.
    $dest = Join-Path $game 'modloader'
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Copy-Item -Path (Join-Path $root 'modloader\*') -Destination $dest -Force
    foreach ($f in Get-ChildItem -LiteralPath $dest -Filter '*.gd' -File) {   # scripts only an older version had
        if (-not (Test-Path -LiteralPath (Join-Path $root "modloader\$($f.Name)"))) { Remove-Item -LiteralPath $f.FullName }
    }
    Write-Utf8 (Join-Path $dest '.gdignore') ''   # a game run from source must not import these
    Write-Utf8 (Join-Path $dest 'INSTALLED.txt') "Groove Mod Loader $version, installed $(Get-Date -Format 'yyyy-MM-dd HH:mm').`r`nRun Uninstall.bat to remove it.`r`n"
    Write-Host '  [ok] Loader copied to modloader\' -ForegroundColor Green

    # 2. The mods folder.
    $mods = Join-Path $game 'mods'
    New-Item -ItemType Directory -Force -Path $mods | Out-Null
    Write-Utf8 (Join-Path $mods '.gdignore') ''
    Write-Host '  [ok] Mods folder ready: mods\' -ForegroundColor Green

    # 3. override.cfg: tells Godot to start the loader with the game, and to open
    #    on the game's own dark blue instead of the Godot logo.
    $cfg = Join-Path $game 'override.cfg'
    $text = ''
    if (Test-Path -LiteralPath $cfg) {
        $text = Remove-OurBlock ([System.IO.File]::ReadAllText($cfg))
        $backup = "$cfg.before-modloader"
        if ($text.Trim() -and -not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $cfg -Destination $backup }
    }
    $script = (Join-Path $dest 'mod_loader.gd').Replace('\', '/')
    $block = "$MarkStart`r`n[application]`r`nboot_splash/show_image=false`r`nboot_splash/bg_color=Color(0, 0.047, 0.094, 1)`r`n`r`n[autoload]`r`nGrooveModLoader=`"*$script`"`r`n$MarkEnd`r`n"
    if ($text.Trim()) { $text = $text.TrimEnd() + "`r`n`r`n" + $block } else { $text = $block }
    Write-Utf8 $cfg $text
    Write-Host '  [ok] Hooked into the game (override.cfg)' -ForegroundColor Green

    # 4. The example mods that come with the download. Older copies of them are replaced,
    #    whatever their file is called; a newer one is left alone.
    $examples = Join-Path $root 'examples'
    if (Test-Path -LiteralPath $examples) {
        foreach ($ex in Get-ChildItem -LiteralPath $examples -Directory) {
            if (-not (Test-Path -LiteralPath (Join-Path $ex.FullName 'settings.json'))) { continue }
            # Each mod is installed as one .zip file (settings.json inside it).
            $target = Join-Path $mods "$($ex.Name).zip"
            $ours = Get-ModInfo ([System.IO.File]::ReadAllText((Join-Path $ex.FullName 'settings.json')))
            $old = @(); $newer = $false
            foreach ($f in Get-ChildItem -LiteralPath $mods -Filter '*.zip' -File) {
                $info = Get-ZipModInfo $f.FullName
                if ($info -and $info.Id -eq $ours.Id) {
                    if (Test-Newer $info.Version $ours.Version) { $newer = $true } else { $old += $f.FullName }
                } elseif ($info -and $f.FullName -eq $target) { $target = Join-Path $mods "$($ours.Id).zip" }   # someone else's mod has that file name
            }
            if ($newer) { Write-Host "  [--] $($ex.Name): a newer one is already in mods\"; continue }
            if ($old.Count -or $Yes -or (Ask-YesNo "  Install the example mod '$($ex.Name)'?" $true)) {
                Compress-Archive -Path (Join-Path $ex.FullName '*') -DestinationPath $target -Force
                foreach ($f in $old) { if ($f -ne $target) { Remove-Item -LiteralPath $f } }
                $did = if ($old.Count) { 'updated' } else { 'added' }
                Write-Host "  [ok] Mod ${did}: mods\$(Split-Path -Leaf $target)" -ForegroundColor Green
            }
        }
    }
    Write-Host ''
    Write-Host '  Done! Start Groove and press the MODS button on the home screen.' -ForegroundColor Cyan
    Write-Host '  More mods: drop each mod''s .zip into the mods folder.'
    exit 0
} catch {
    Write-Host ''
    Write-Host "  Install stopped: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
