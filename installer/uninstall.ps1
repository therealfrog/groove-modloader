# Groove Mod Loader uninstaller. Double-click Uninstall.bat, or:
#   uninstall.ps1 [-GameDir <folder>] [-RemoveMods | -KeepMods]
param([string]$GameDir, [switch]$RemoveMods, [switch]$KeepMods)
. (Join-Path $PSScriptRoot 'common.ps1')

Write-Host ''
Write-Host '  Groove Mod Loader - uninstaller' -ForegroundColor Cyan
Write-Host ''
try {
    $game = Find-GrooveFolder $GameDir 'remove the mod loader from'
    Write-Host "  Game folder: $game"

    # 1. Unhook: take our block out of override.cfg (the file goes if nothing else is in it).
    $cfg = Join-Path $game 'override.cfg'
    if (Test-Path -LiteralPath $cfg) {
        $text = Remove-OurBlock ([System.IO.File]::ReadAllText($cfg))
        if ($text.Trim()) { Write-Utf8 $cfg ($text.TrimEnd() + "`r`n") } else { Remove-Item -LiteralPath $cfg }
        Remove-Item -LiteralPath "$cfg.before-modloader" -ErrorAction SilentlyContinue
    }
    Write-Host '  [ok] Unhooked from the game (override.cfg)' -ForegroundColor Green

    # 2. The loader's scripts.
    $dest = Join-Path $game 'modloader'
    if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
    Write-Host '  [ok] Loader removed (modloader\)' -ForegroundColor Green

    # 3. The loader's own files in Groove's save folder (unpacked zips, the bike choice, the log).
    foreach ($ud in @((Join-Path $env:APPDATA 'Groove'), (Join-Path $env:APPDATA 'Godot\app_userdata\Groove'))) {
        foreach ($f in @('mod_loader_zips', 'mod_loader.cfg', 'mod_loader.log', 'mod_loader_boot_splash.png')) {
            $p = Join-Path $ud $f
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
        }
    }
    Write-Host '  [ok] Loader settings and cache cleared' -ForegroundColor Green

    # 4. The mods: kept unless asked, so a reinstall brings them back.
    $mods = Join-Path $game 'mods'
    if (Test-Path -LiteralPath $mods) {
        $drop = $RemoveMods -or (-not $KeepMods -and (Ask-YesNo '  Also delete the mods folder and every mod in it?' $false))
        if ($drop) {
            Remove-Item -LiteralPath $mods -Recurse -Force
            Write-Host '  [ok] Mods folder deleted' -ForegroundColor Green
        } else {
            Write-Host '  [--] Mods folder kept (the game ignores it without the loader)'
        }
    }
    Write-Host ''
    Write-Host '  Done. Groove is back to normal.' -ForegroundColor Cyan
    exit 0
} catch {
    Write-Host ''
    Write-Host "  Uninstall stopped: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
