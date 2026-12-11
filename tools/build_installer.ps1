param(
    [string]$Version = "1.0.0",
    [ValidateSet("auto", "release", "debug")]
    [string]$Mode = "auto",
    [switch]$Zip,
    [switch]$NoPause
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectDir = Split-Path -Parent $ScriptDir
$BuildsDir = Join-Path $ProjectDir "builds"
$StagingDir = Join-Path ([System.IO.Path]::GetTempPath()) "SoloFarm_Installer_Staging"
$AppStageDir = Join-Path $StagingDir "app"
$TemplateCs = Join-Path $ScriptDir "installer_template.cs"

function Find-GodotConsole {
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($env:GODOT_EXE -and (Test-Path $env:GODOT_EXE)) {
        $candidates.Add($env:GODOT_EXE)
    }

    $parentDir = Split-Path -Parent $ProjectDir
    $searchDirs = @(
        $ProjectDir,
        $parentDir,
        "C:\Test",
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links"),
        (Join-Path $env:USERPROFILE "scoop\apps"),
        "C:\Program Files",
        "C:\Godot",
        "D:\Godot",
        (Join-Path $env:USERPROFILE "Downloads"),
        (Join-Path $env:USERPROFILE "Desktop")
    )

    foreach ($dir in $searchDirs) {
        if (-not $dir -or -not (Test-Path $dir)) { continue }
        Get-ChildItem -Path $dir -Filter "*Godot*_console.exe" -File -ErrorAction SilentlyContinue | ForEach-Object { $candidates.Add($_.FullName) }
        Get-ChildItem -Path $dir -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue | ForEach-Object { $candidates.Add($_.FullName) }
        Get-ChildItem -Path $dir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            Get-ChildItem -Path $_.FullName -Filter "*Godot*_console.exe" -File -ErrorAction SilentlyContinue | ForEach-Object { $candidates.Add($_.FullName) }
            Get-ChildItem -Path $_.FullName -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue | ForEach-Object { $candidates.Add($_.FullName) }
        }
    }

    foreach ($c in $candidates) {
        if ($c -match "4\.7\.2" -and $c -match "_console\.exe$" -and (Test-Path $c)) { return $c }
    }
    foreach ($c in $candidates) {
        if ($c -match "_console\.exe$" -and (Test-Path $c)) { return $c }
    }
    foreach ($c in $candidates) {
        if (Test-Path $c) {
            $con = $c -replace "\.exe$", "_console.exe"
            if (Test-Path $con) { return $con }
            return $c
        }
    }

    foreach ($cmdName in @("Godot_v4.7.2-stable_win64_console.exe", "Godot_v4.7.2-stable_win64.exe", "godot4.exe", "godot.exe")) {
        $cmd = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }
    return $null
}

function Find-CscCompiler {
    $net64 = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
    $net32 = "C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe"
    if (Test-Path $net64) { return $net64 }
    if (Test-Path $net32) { return $net32 }
    throw "Cannot find .NET Framework csc.exe (v4.0.30319)."
}

function Resolve-ExportTemplate {
    param([string]$RequestedMode)

    $tplRoot = Join-Path $env:APPDATA "Godot\export_templates"
    $tplDir = Join-Path $tplRoot "4.7.2.stable"
    if (-not (Test-Path $tplDir) -and (Test-Path $tplRoot)) {
        $found = Get-ChildItem -Path $tplRoot -Directory -Filter "4.7*" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { $tplDir = $found.FullName }
    }

    if (-not (Test-Path $tplDir)) {
        throw "Godot export templates directory not found: $tplDir"
    }

    $relTpl = Join-Path $tplDir "windows_release_x86_64.exe"
    $dbgTpl = Join-Path $tplDir "windows_debug_x86_64.exe"
    $hasRel = Test-Path $relTpl
    $hasDbg = Test-Path $dbgTpl

    if ($RequestedMode -eq "release") {
        if (-not $hasRel) { throw "Release template not found: $relTpl" }
        return @{ Mode = "release"; Flag = "--export-release"; Template = $relTpl }
    }
    if ($RequestedMode -eq "debug") {
        if (-not $hasDbg) { throw "Debug template not found: $dbgTpl" }
        return @{ Mode = "debug"; Flag = "--export-debug"; Template = $dbgTpl }
    }
    if ($hasRel) {
        return @{ Mode = "release"; Flag = "--export-release"; Template = $relTpl }
    }
    if ($hasDbg) {
        Write-Host "[SoloFarm] Note: windows_release_x86_64.exe not installed; using windows_debug_x86_64.exe (--export-debug)."
        return @{ Mode = "debug"; Flag = "--export-debug"; Template = $dbgTpl }
    }
    throw "Neither windows_release_x86_64.exe nor windows_debug_x86_64.exe found in $tplDir"
}

function Ensure-ExportPresets {
    $cfgPath = Join-Path $ProjectDir "export_presets.cfg"
    if (Test-Path $cfgPath) {
        $content = Get-Content -Path $cfgPath -Raw -Encoding UTF8
        if ($content -match 'name="Windows Desktop"') {
            return
        }
    }

    $presetContent = @"
[preset.0]

name="Windows Desktop"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter="tests/*,tools/*,builds/*"
export_path="builds/SoloFarm.exe"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
"@
    [System.IO.File]::WriteAllText($cfgPath, $presetContent, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "[SoloFarm] Created export_presets.cfg (embed_pck=true, all_resources)."
}

function Build-MultiSizeIcon {
    param(
        [string]$GodotExe,
        [string]$SourcePngOut,
        [string]$IcoOutPath
    )

    $webpSrc = Join-Path $ProjectDir "assets\sprites\ui\guochao\farmer.webp"
    $mkIconGd = Join-Path $StagingDir "mkicon.gd"
    $srcPathFwd = $webpSrc.Replace("\", "/")
    $dstPathFwd = $SourcePngOut.Replace("\", "/")

    $gdCode = @"
extends SceneTree
func _init() -> void:
	var img := Image.load_from_file("$srcPathFwd")
	if img != null and not img.is_empty():
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		img.save_png("$dstPathFwd")
	quit(0)
"@
    [System.IO.File]::WriteAllText($mkIconGd, $gdCode, (New-Object System.Text.UTF8Encoding($false)))
    & $GodotExe --headless --path $ProjectDir --script $mkIconGd | Out-Null

    Add-Type -AssemblyName System.Drawing
    if (Test-Path $SourcePngOut) {
        $srcBmp = New-Object System.Drawing.Bitmap($SourcePngOut)
    } else {
        $srcBmp = New-Object System.Drawing.Bitmap(256, 256)
        $gFallback = [System.Drawing.Graphics]::FromImage($srcBmp)
        $gFallback.Clear([System.Drawing.Color]::FromArgb(255, 53, 111, 74))
        $gFallback.Dispose()
    }

    $sizes = @(16, 32, 48, 64, 128)
    $entries = New-Object System.Collections.Generic.List[byte[]]

    foreach ($sz in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap($sz, $sz, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.DrawImage($srcBmp, 0, 0, $sz, $sz)
        $g.Dispose()

        $rect = New-Object System.Drawing.Rectangle(0, 0, $sz, $sz)
        $bmpData = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $stride = [Math]::Abs($bmpData.Stride)
        $rawPixels = New-Object byte[] ($stride * $sz)
        [System.Runtime.InteropServices.Marshal]::Copy($bmpData.Scan0, $rawPixels, 0, $rawPixels.Length)
        $bmp.UnlockBits($bmpData)
        $bmp.Dispose()

        $andRowBytes = [int]([Math]::Floor(($sz + 31) / 32) * 4)
        $andMaskSize = $andRowBytes * $sz

        $ms = New-Object System.IO.MemoryStream
        $bw = New-Object System.IO.BinaryWriter($ms)
        # BITMAPINFOHEADER (40 bytes)
        $bw.Write([int]40)
        $bw.Write([int]$sz)
        $bw.Write([int]($sz * 2))
        $bw.Write([int16]1)
        $bw.Write([int16]32)
        $bw.Write([int]0)
        $bw.Write([int]($sz * $sz * 4))
        $bw.Write([int]0)
        $bw.Write([int]0)
        $bw.Write([int]0)
        $bw.Write([int]0)

        # Bottom-up BGRA XOR data
        for ($y = $sz - 1; $y -ge 0; $y--) {
            $bw.Write($rawPixels, $y * $stride, $sz * 4)
        }
        # Bottom-up 1bpp AND mask
        for ($y = $sz - 1; $y -ge 0; $y--) {
            $rowMask = New-Object byte[] $andRowBytes
            for ($x = 0; $x -lt $sz; $x++) {
                $alpha = $rawPixels[($y * $stride) + ($x * 4) + 3]
                if ($alpha -lt 128) {
                    $byteIdx = [int][Math]::Floor($x / 8)
                    $bitMask = [byte](128 -shr ($x % 8))
                    $rowMask[$byteIdx] = $rowMask[$byteIdx] -bor $bitMask
                }
            }
            $bw.Write($rowMask)
        }
        $bw.Flush()
        $entries.Add($ms.ToArray())
        $bw.Dispose()
        $ms.Dispose()
    }
    $srcBmp.Dispose()

    $icoFs = New-Object System.IO.FileStream($IcoOutPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    $icoBw = New-Object System.IO.BinaryWriter($icoFs)
    $icoBw.Write([int16]0)
    $icoBw.Write([int16]1)
    $icoBw.Write([int16]$sizes.Count)

    $offset = 6 + (16 * $sizes.Count)
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $sz = $sizes[$i]
        $data = $entries[$i]
        $icoBw.Write([byte]$(if ($sz -ge 256) { 0 } else { $sz }))
        $icoBw.Write([byte]$(if ($sz -ge 256) { 0 } else { $sz }))
        $icoBw.Write([byte]0)
        $icoBw.Write([byte]0)
        $icoBw.Write([int16]1)
        $icoBw.Write([int16]32)
        $icoBw.Write([int]$data.Length)
        $icoBw.Write([int]$offset)
        $offset += $data.Length
    }
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $icoBw.Write($entries[$i])
    }
    $icoBw.Dispose()
    $icoFs.Dispose()
}

function Pack-PayloadGZip {
    param(
        [string]$SourceDir,
        [string]$OutGzPath
    )

    $files = Get-ChildItem -Path $SourceDir -Recurse -File | Sort-Object FullName
    if ($files.Count -eq 0) {
        throw "No exported files found in $SourceDir"
    }

    $fsOut = New-Object System.IO.FileStream($OutGzPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    $gz = New-Object System.IO.Compression.GZipStream($fsOut, [System.IO.Compression.CompressionMode]::Compress)
    $bw = New-Object System.IO.BinaryWriter($gz, [System.Text.Encoding]::UTF8)

    $bw.Write([int]$files.Count)
    $baseLen = $SourceDir.TrimEnd('\').Length + 1
    $buf = New-Object byte[] 81920

    foreach ($f in $files) {
        $rel = $f.FullName.Substring($baseLen).Replace('\', '/')
        $bw.Write([string]$rel)
        $bw.Write([int64]$f.Length)
        $inStream = [System.IO.File]::OpenRead($f.FullName)
        try {
            while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
                $bw.Write($buf, 0, $read)
            }
        } finally {
            $inStream.Dispose()
        }
    }

    $bw.Flush()
    $bw.Dispose()
    $gz.Dispose()
    $fsOut.Dispose()
}

try {
    Write-Host "============================================================"
    Write-Host "  SoloFarm Windows Installer Builder"
    Write-Host "============================================================"

    $GodotConsole = Find-GodotConsole
    if (-not $GodotConsole) {
        throw "Godot 4.7.2 executable not found. Set GODOT_EXE env var or place Godot in C:\Test."
    }
    $CscExe = Find-CscCompiler
    $ExportInfo = Resolve-ExportTemplate -RequestedMode $Mode

    Write-Host "[1/6] Godot binary : $GodotConsole"
    Write-Host "[1/6] Export mode  : $($ExportInfo.Mode) ($($ExportInfo.Flag))"
    Write-Host "[1/6] C# compiler  : $CscExe"

    if (Test-Path $StagingDir) {
        Remove-Item -Path $StagingDir -Recurse -Force
    }
    New-Item -Path $AppStageDir -ItemType Directory -Force | Out-Null
    New-Item -Path $BuildsDir -ItemType Directory -Force | Out-Null

    Write-Host "[2/6] Ensuring resource imports and export preset..."
    Ensure-ExportPresets
    & $GodotConsole --headless --path $ProjectDir --import --quit
    if ($LASTEXITCODE -ne 0) {
        throw "Godot asset import failed with exit code $LASTEXITCODE"
    }

    Write-Host "[3/6] Generating multi-resolution SoloFarm.ico..."
    $icoPath = Join-Path $StagingDir "app.ico"
    $srcPng = Join-Path $StagingDir "icon_src.png"
    Build-MultiSizeIcon -GodotExe $GodotConsole -SourcePngOut $srcPng -IcoOutPath $icoPath
    Copy-Item -Path $icoPath -Destination (Join-Path $AppStageDir "SoloFarm.ico") -Force

    Write-Host "[4/6] Exporting standalone SoloFarm.exe..."
    $exportedExe = Join-Path $AppStageDir "SoloFarm.exe"
    & $GodotConsole --headless --path $ProjectDir $ExportInfo.Flag "Windows Desktop" $exportedExe
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $exportedExe)) {
        throw "Godot export failed with exit code $LASTEXITCODE"
    }
    $exeMb = [Math]::Round((Get-Item $exportedExe).Length / 1MB, 2)
    Write-Host "      Exported SoloFarm.exe ($exeMb MB)"

    Write-Host "[5/6] Compiling Uninstaller and compressing payload..."
    $manifestPath = Join-Path $StagingDir "manifest.txt"
    $manifestBody = "version=$Version`nkind=$($ExportInfo.Mode)`n"
    [System.IO.File]::WriteAllText($manifestPath, $manifestBody, (New-Object System.Text.UTF8Encoding($false)))

    $uninstExe = Join-Path $AppStageDir "Uninstall.exe"
    & $CscExe /nologo /target:winexe /platform:anycpu /utf8output /codepage:65001 /optimize+ /define:UNINSTALLER_ONLY `
        "/win32icon:$icoPath" `
        "/resource:$manifestPath,SoloFarm.manifest.txt" `
        "/resource:$icoPath,SoloFarm.app.ico" `
        /reference:System.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
        "/out:$uninstExe" $TemplateCs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $uninstExe)) {
        throw "Failed to compile Uninstall.exe"
    }

    $payloadGz = Join-Path $StagingDir "payload.gz"
    Pack-PayloadGZip -SourceDir $AppStageDir -OutGzPath $payloadGz
    $gzMb = [Math]::Round((Get-Item $payloadGz).Length / 1MB, 2)
    Write-Host "      Compressed payload archive ($gzMb MB)"

    Write-Host "[6/6] Compiling final Windows setup installer..."
    $setupExe = Join-Path $BuildsDir "SoloFarm_Setup_win64.exe"
    & $CscExe /nologo /target:winexe /platform:anycpu /utf8output /codepage:65001 /optimize+ `
        "/win32icon:$icoPath" `
        "/resource:$manifestPath,SoloFarm.manifest.txt" `
        "/resource:$icoPath,SoloFarm.app.ico" `
        "/resource:$payloadGz,SoloFarm.payload.gz" `
        /reference:System.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
        "/out:$setupExe" $TemplateCs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $setupExe)) {
        throw "Failed to compile $setupExe"
    }

    if ($Zip) {
        $zipPath = Join-Path $BuildsDir "SoloFarm_win64_portable.zip"
        if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
        $zipFiles = @(
            (Join-Path $AppStageDir "SoloFarm.exe"),
            (Join-Path $AppStageDir "SoloFarm.ico")
        )
        $extraDlls = Get-ChildItem -Path $AppStageDir -Filter "*.dll" -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }
        $extraPck = Get-ChildItem -Path $AppStageDir -Filter "*.pck" -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }
        $allZip = $zipFiles + $extraDlls + $extraPck | Where-Object { Test-Path $_ }
        Compress-Archive -Path $allZip -DestinationPath $zipPath -CompressionLevel Optimal
        Write-Host "      Portable archive : $zipPath"
    }

    Remove-Item -Path $StagingDir -Recurse -Force -ErrorAction SilentlyContinue

    $setupMb = [Math]::Round((Get-Item $setupExe).Length / 1MB, 2)
    Write-Host ""
    Write-Host "[SUCCESS] Installer built: $setupExe ($setupMb MB)"
    Write-Host "          Silent install : `"$setupExe`" /S [/D=C:\Path\SoloFarm]"
    exit 0
}
catch {
    Write-Host ""
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
