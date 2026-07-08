param(
    [switch]$C,
    [switch]$H,
    [string]$D = (Get-Location).Path,
    [string]$S,
    [switch]$R,
    [string]$SevenZip = $(if ($IsLinux) { '7z' } else { 'C:\Program Files\7-Zip\7z.exe' })
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

if ($H -or -not $S) {
    Write-Host "Usage: script.ps1 -S system [-D dir] [-R] [-C] [-H]" -ForegroundColor Cyan
    Write-Host "-S: ps1, dreamcast, ps2, gamecube, wii (required)" -ForegroundColor Cyan
    Write-Host "-D: directory to process (default current)" -ForegroundColor Cyan
    Write-Host "-R: recurse subdirectories" -ForegroundColor Cyan
    Write-Host "-C: cleanup originals after success" -ForegroundColor Cyan
    Write-Host "-H: show this help" -ForegroundColor Cyan
    return
}

$S = $S.ToLower()
if ($S -notin @('ps1', 'dreamcast', 'ps2', 'gamecube', 'wii')) { throw "Invalid system: $S" }

$has7z = if ($IsLinux) {
    $null -ne (Get-Command $SevenZip -ErrorAction SilentlyContinue)
} else {
    Test-Path $SevenZip
}
if (-not $has7z) { Write-Warning "7-Zip not found at $SevenZip, skipping archived files. Download from https://7-zip.org/download.html" }

$needChdman = $S -in @('ps1', 'dreamcast', 'ps2')
$needDolphinTool = $S -in @('gamecube', 'wii')
$needUnecm = $S -eq 'ps1'

function Check-Tool ($name, $url, $note = '') {
    $scriptDir = Split-Path -Parent $PSCommandPath
    $candidates = if ($name -is [System.Array]) { $name } else { @($name) }

    foreach ($n in $candidates) {
        $localPath = Join-Path $scriptDir ("$n.exe")
        $localPathAlt = Join-Path $scriptDir $n
        if (Test-Path $localPath) { return $localPath }
        if (Test-Path $localPathAlt) { return $localPathAlt }
        $cmd = Get-Command $n -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }

    $displayName = ($candidates -join ', ')
    Write-Warning "$displayName not found."
    Write-Host "Download from $url$note" -ForegroundColor Yellow
    if ($env:ROM_COMPRESSOR_NONINTERACTIVE -eq '1') {
        Write-Warning "ROM_COMPRESSOR_NONINTERACTIVE=1: continuing without $displayName"
        return $false
    }
    Write-Host "Continue without it? (y/n)" -ForegroundColor Yellow
    $ans = Read-Host
    if ($ans -ne 'y') { exit }
    return $false
}

$chdmanPath = if ($needChdman) { Check-Tool 'chdman' 'https://github.com/umageddon/namDHC/releases' } else { $true }
$hasChdman = if ($needChdman) { $chdmanPath -ne $false } else { $true }
$DolphinToolPath = if ($needDolphinTool) {
    Check-Tool @('dolphin-tool', 'DolphinTool') 'https://dolphin-emu.org/download/' ' - install Dolphin; use dolphin-tool on Linux or DolphinTool.exe on Windows'
} else { $true }
$hasDolphinTool = if ($needDolphinTool) { $DolphinToolPath -ne $false } else { $true }
$unecmPath = if ($needUnecm) { Check-Tool @('unecm', 'ECM_Decompressor') 'https://www.romhacking.net/utilities/1177/' ' - download unecm.exe' } else { $true }
$hasUnecm = if ($needUnecm) { $unecmPath -ne $false } else { $true }

$success = @()
$failed = @()

# Archive patterns are now handled inline with Where-Object filtering
$imageExtensions = if ($S -eq 'ps2') { @('.iso') } elseif ($S -eq 'gamecube') { @('.iso', '.gcm') } elseif ($S -eq 'wii') { @('.iso') } else { @('.cue', '.gdi', '.ccd') }
switch ($S) {
    'ps1'      { $passThroughExtensions = @('.chd') }
    'dreamcast'{ $passThroughExtensions = @('.chd', '.cdi') }
    'ps2'      { $passThroughExtensions = @('.chd') }
    'gamecube' { $passThroughExtensions = @('.gcz', '.rvz', '.wia') }
    'wii'      { $passThroughExtensions = @('.wbfs', '.gcz', '.rvz', '.wia') }
    default    { $passThroughExtensions = @() }
}
$ecmPattern = '*.ecm'

function Convert-Image ($img, $destDir = $null, $overrideBaseName = $null) {
    $dir = if ($destDir) { $destDir } else { $img.Directory.FullName }
    $outExt = if ($needDolphinTool) { '.gcz' } else { '.chd' }
    $baseName = if ($overrideBaseName) { $overrideBaseName } else { $img.BaseName }
    $out = Join-Path $dir ($baseName + $outExt)
    if (Test-Path -LiteralPath $out) {
        Write-Host "Skipping (output exists): $($img.Name)" -ForegroundColor Yellow
        return $true
    }
    try {
        Write-Host "Converting: $($img.Name) -> $out" -ForegroundColor Green
        if ($needDolphinTool -and $hasDolphinTool) {
            & $DolphinToolPath convert -f gcz -c zstd --block 32768 --scrub -i $img.FullName -o $out | Write-Host
        } elseif ($hasChdman) {
            $comp = if ($S -eq 'ps2') { '-c', 'zlib' } else { }
            & $chdmanPath createcd $comp -i $img.FullName -o $out | Write-Host
        } else {
            throw "Required tool missing"
        }
        if (-not $?) { throw "Conversion failed" }
        $success += $img.FullName
        if ($C) {
            Remove-Item $img.FullName -Force
            if ($img.Extension -in @('.cue', '.gdi', '.ccd')) {
                $content = Get-Content $img.FullName -ErrorAction SilentlyContinue
                if ($content) {
                    $bins = $content | ForEach-Object { if ($_ -match 'FILE\s+["'']?(.+?)["'']?\s+BINARY') { $matches[1] } } | ForEach-Object { Join-Path $($img.Directory.FullName) $_ }
                    $bins | Where-Object { Test-Path $_ } | Remove-Item -Force
                }
                if ($img.Extension -eq '.ccd') {
                    $base = $img.BaseName
                    Remove-Item (Join-Path $($img.Directory.FullName) "$base.img") -Force -ErrorAction SilentlyContinue
                    Remove-Item (Join-Path $($img.Directory.FullName) "$base.sub") -Force -ErrorAction SilentlyContinue
                }
            }
        }
        return $true
    } catch {
        $failed += "$($img.FullName): $($_.Exception.Message)"
        return $false
    }
}

Write-Host "Starting batch conversion for $S..." -ForegroundColor Cyan

if ($has7z) {
    $archives = @(Get-ChildItem -LiteralPath $D -File -Recurse:$R | Where-Object { $_.Extension -in @('.7z', '.zip', '.rar') } | Sort-Object Name)
    Write-Host "Found $($archives.Count) archives..." -ForegroundColor Cyan
    foreach ($arch in $archives) {
        $subDir = Join-Path $arch.Directory.FullName $arch.BaseName
        if (Test-Path $subDir) {
            Write-Host "Subdir exists, skipping extract: $($arch.Name)" -ForegroundColor Yellow
            continue
        }
        try {
            New-Item -ItemType Directory -Path $subDir | Out-Null
            Write-Host "Extracting: $($arch.Name) to $subDir" -ForegroundColor Green
            & $SevenZip x $arch.FullName -o"$subDir" -y | Out-Null
            if (-not $?) { throw "Extraction failed" }
            $success += $arch.FullName + ' extracted'

            # Process extracted content immediately
            if ($hasUnecm -and $needUnecm) {
                $subEcms = @(Get-ChildItem $subDir -Filter $ecmPattern -File -Recurse)
                foreach ($subEcm in $subEcms) {
                    try {
                        Write-Host "Decompressing ECM: $($subEcm.Name)" -ForegroundColor Green
                        & $unecmPath $subEcm.FullName | Write-Host
                        if ($?) { $success += $subEcm.FullName } else { throw "ECM decompress failed" }
                    } catch {
                        $failed += "$($subEcm.FullName): $($_.Exception.Message)"
                    }
                }
            }
            $subPass = @(Get-ChildItem $subDir -File -Recurse | Where-Object { $passThroughExtensions -contains $_.Extension.ToLower() } | Sort-Object Name)
            $subImages = @(Get-ChildItem $subDir -File -Recurse | Where-Object { $imageExtensions -contains $_.Extension.ToLower() } | Sort-Object Name)
            $convertedAny = $false
            # Pass-through preferred compressed formats: move out and rename
            if ($subPass.Count -gt 0) {
                if ($subPass.Count -eq 1) {
                    $target = Join-Path $arch.Directory.FullName ("$($arch.BaseName)$($subPass[0].Extension.ToLower())")
                    Move-Item -LiteralPath $subPass[0].FullName -Destination $target -Force
                    $success += $target
                    $convertedAny = $true
                } else {
                    $idx = 1
                    foreach ($p in $subPass) {
                        $target = Join-Path $arch.Directory.FullName ("$($arch.BaseName) ($idx)$($p.Extension.ToLower())")
                        Move-Item -LiteralPath $p.FullName -Destination $target -Force
                        $success += $target
                        $convertedAny = $true
                        $idx++
                    }
                }
            }
            if ($subImages.Count -eq 1) {
                $ok = Convert-Image $subImages[0] $arch.Directory.FullName $arch.BaseName
                if ($ok) { $convertedAny = $true }
            } elseif ($subImages.Count -gt 1) {
                $index = 1
                foreach ($subImg in $subImages) {
                    $targetName = "$($arch.BaseName) ($index)"
                    $ok = Convert-Image $subImg $arch.Directory.FullName $targetName
                    if ($ok) { $convertedAny = $true }
                    $index++
                }
            }

            # Clean up extracted directory after processing
            if (Test-Path $subDir) {
                Remove-Item $subDir -Recurse -Force
                Write-Host "Cleaned up: $subDir" -ForegroundColor Gray
            }

            # Clean up archive if requested and conversion was successful
            if ($C -and $convertedAny) {
                Remove-Item $arch.FullName -Force
                Write-Host "Cleaned up archive: $($arch.Name)" -ForegroundColor Gray
            }
        } catch {
            $failed += "$($arch.FullName): $($_.Exception.Message)"
        }
    }
}

if ($hasUnecm -and $needUnecm -and $S -eq 'ps1') {
    $ecms = @(Get-ChildItem -LiteralPath $D -Filter $ecmPattern -File -Recurse:$R | Sort-Object Name)
    foreach ($ecm in $ecms) {
        try {
            Write-Host "Decompressing ECM: $($ecm.Name)" -ForegroundColor Green
            & $unecmPath $ecm.FullName | Write-Host
            if ($?) { $success += $ecm.FullName } else { throw "ECM decompress failed" }
        } catch {
            $failed += "$($ecm.FullName): $($_.Exception.Message)"
        }
    }
}

# Also process any loose images found directly under -D
$images = @(Get-ChildItem -LiteralPath $D -File -Recurse:$R | Where-Object { $imageExtensions -contains $_.Extension.ToLower() } | Sort-Object Name)
Write-Host "Found $($images.Count) images to process..." -ForegroundColor Cyan
foreach ($img in $images) {
    Convert-Image $img
}

if ($S -eq 'wii' -and $hasDolphinTool) {
    $rvzFiles = @(Get-ChildItem -LiteralPath $D -Filter '*.rvz' -File -Recurse:$R | Sort-Object Name)
    Write-Host "Found $($rvzFiles.Count) RVZ images to convert to GCZ..." -ForegroundColor Cyan
    foreach ($rvz in $rvzFiles) {
        $gczOut = Join-Path $rvz.Directory.FullName ($rvz.BaseName + '.gcz')
        if (Test-Path -LiteralPath $gczOut) {
            Write-Host "Skipping (GCZ exists): $($rvz.Name)" -ForegroundColor Yellow
            continue
        }
        try {
            Write-Host "Converting RVZ: $($rvz.Name) -> $gczOut" -ForegroundColor Green
            & $DolphinToolPath convert -f gcz -c zstd --block 32768 --scrub -i $rvz.FullName -o $gczOut | Write-Host
            if (-not $?) { throw "RVZ conversion failed" }
            $success += $rvz.FullName + ' -> gcz'
            if ($C) { Remove-Item -LiteralPath $rvz.FullName -Force }
        } catch {
            $failed += "$($rvz.FullName): $($_.Exception.Message)"
        }
    }
}

if ($S -eq 'wii') {
    $witPath = Check-Tool 'wit' 'https://github.com/Wiimm/wiimms-iso-tools' ' - or use nix develop / rom-compressor-linux.sh'
    $hasWit = $witPath -ne $false
    $wbfsFiles = @(Get-ChildItem -LiteralPath $D -Filter '*.wbfs' -File -Recurse:$R | Sort-Object Name)
    Write-Host "Found $($wbfsFiles.Count) WBFS images to convert to ISO..." -ForegroundColor Cyan
    foreach ($wbfs in $wbfsFiles) {
        $isoOut = Join-Path $wbfs.Directory.FullName ($wbfs.BaseName + '.iso')
        if (Test-Path -LiteralPath $isoOut) {
            Write-Host "Skipping (ISO exists): $($wbfs.Name)" -ForegroundColor Yellow
            continue
        }
        if (-not $hasWit) {
            $failed += "$($wbfs.FullName): wit not available for WBFS conversion"
            continue
        }
        try {
            Write-Host "Converting WBFS: $($wbfs.Name) -> $isoOut" -ForegroundColor Green
            $witSrc = $wbfs.FullName
            $witDst = $isoOut
            if ($witSrc -match '\s') {
                $witTmp = Join-Path ([System.IO.Path]::GetTempPath()) ("rom-compressor-" + $wbfs.BaseName)
                New-Item -ItemType Directory -Path $witTmp -Force | Out-Null
                $witLink = Join-Path $witTmp $wbfs.Name
                if (-not (Test-Path -LiteralPath $witLink)) {
                    New-Item -ItemType SymbolicLink -Path $witLink -Target $wbfs.FullName | Out-Null
                }
                $witSrc = $witLink
                $witDst = Join-Path $witTmp ($wbfs.BaseName + '.iso')
            }
            & $witPath @('copy', $witSrc, $witDst) | Write-Host
            if (-not $?) { throw "WBFS conversion failed" }
            if ($witDst -ne $isoOut) {
                Move-Item -LiteralPath $witDst -Destination $isoOut -Force
            }
            $success += $wbfs.FullName + ' -> iso'
            if ($C) {
                Remove-Item $wbfs.FullName -Force
            }
        } catch {
            $failed += "$($wbfs.FullName): $($_.Exception.Message)"
        }
    }
}

# Archive cleanup is now handled per archive in the processing loop

if ($success.Count -gt 0) {
    Write-Host "Succeeded:" -ForegroundColor Green
    $success | ForEach-Object { Write-Host $_ }
}
if ($failed.Count -gt 0) {
    Write-Host "Failed:" -ForegroundColor Red
    $failed | ForEach-Object { Write-Host $_ }
}

Write-Host "All done." -ForegroundColor Cyan