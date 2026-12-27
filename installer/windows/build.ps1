# Builds dist\GrooveModLoader-<version>-Setup.exe with the C# compiler that comes
# with Windows (no downloads needed). Run build.cmd, or:  build.ps1 [-Out <file>]
param([string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$here = $PSScriptRoot
$root = Split-Path -Parent (Split-Path -Parent $here)
$version = (Select-String -LiteralPath (Join-Path $root 'modloader\mod_loader.gd') -Pattern 'const VERSION := "([^"]+)"').Matches[0].Groups[1].Value
if (-not $Out) { $Out = Join-Path $root "dist\GrooveModLoader-$version-Setup.exe" }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Out) | Out-Null

# Adds every file under $dir to $zip, named $prefix/<path with forward slashes>.
function Add-Folder($zip, [string]$dir, [string]$prefix) {
    $base = (Resolve-Path -LiteralPath $dir).Path.TrimEnd('\') + '\'
    foreach ($f in Get-ChildItem -LiteralPath $dir -Recurse -File) {
        $name = $prefix + $f.FullName.Substring($base.Length).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $name) | Out-Null
    }
}

# payload.zip: modloader/*.gd with their fingerprint.txt (tools/fingerprint.py) and mods/<example>.zip (each example mod is itself a zip).
$work = Join-Path ([System.IO.Path]::GetTempPath()) ("groove-setup-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $work 'mods') | Out-Null
try {
    foreach ($ex in Get-ChildItem -LiteralPath (Join-Path $root 'examples') -Directory) {
        if (-not (Test-Path -LiteralPath (Join-Path $ex.FullName 'settings.json'))) { continue }
        $z = [System.IO.Compression.ZipFile]::Open((Join-Path $work "mods\$($ex.Name).zip"), 'Create')
        try { Add-Folder $z $ex.FullName '' } finally { $z.Dispose() }
    }
    $payload = Join-Path $work 'payload.zip'
    $z = [System.IO.Compression.ZipFile]::Open($payload, 'Create')
    try {
        foreach ($f in Get-ChildItem -Path (Join-Path $root 'modloader\*') -Include '*.gd', 'fingerprint.txt' -File) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f.FullName, "modloader/$($f.Name)") | Out-Null
        }
        Add-Folder $z (Join-Path $work 'mods') 'mods/'
    } finally { $z.Dispose() }

    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    & $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$Out" "/win32icon:$here\setup.ico" `
        "/resource:$payload,payload.zip" "/resource:$here\banner.jpg,banner.jpg" "/resource:$here\setup.ico,setup.ico" `
        /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll `
        "$here\Setup.cs"
    if ($LASTEXITCODE -ne 0) { throw 'The compiler reported errors.' }
    Write-Host "Built $Out"
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
