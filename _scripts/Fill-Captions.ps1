# ============================================================
#  FILL CAPTIONS FROM YOUR LIGHTROOM EXPORTS
# ============================================================
#  The photos on the site have had their camera data stripped (the
#  optimiser does that). Your Lightroom export folders still have it.
#  This step finds each site photo in those folders - same filename,
#  then a pixel comparison so a reused Sony number can't match the
#  wrong frame - and writes the camera settings into captions.txt:
#
#      path | caption | 1/1600s f/6.3 433mm | 2024-08-06 . FE 200-600mm
#
#  Column 3 (settings) shows in the viewer. Column 4 is a hint for you
#  while writing captions; the site ignores it. Only EMPTY cells are
#  filled - anything you typed stays. Captions are never invented.
#
#  A fuller hint (which export folder the frame came from) goes to
#  _scripts\caption-hints.txt, which stays on this PC (gitignored).
#
#  Exit code: 0 nothing changed, 2 captions.txt changed, 1 problem.
# ============================================================

param([switch]$Quiet)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)   # site root is one level up
Add-Type -AssemblyName System.Drawing

# Where your exports live. Missing drives are skipped, not errors.
$exportRoots = @("F:\Lightroom Export", "H:\My Drive\Lightroom Export")
$skipDirs    = @("iPod Photo Cache", "thumbs")

$captionsFile = "captions.txt"
$hintsFile    = Join-Path $PSScriptRoot "caption-hints.txt"
if (-not (Test-Path $captionsFile)) { Write-Host "  captions.txt not found - run UPDATE WEBSITE.bat first."; exit 0 }

$roots = @($exportRoots | Where-Object { Test-Path $_ })
if ($roots.Count -eq 0) {
    if (-not $Quiet) { Write-Host "  No export folder is reachable (F: / H: not mounted) - skipping." -ForegroundColor Yellow }
    exit 0
}

# ---- which site photos still need settings ----------------------------------
$lines = @(Get-Content $captionsFile -Encoding UTF8)
$todo = @{}
for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*(#|$)') { continue }
    $parts = $l -split '\|'
    $path = $parts[0].Trim().Replace('\', '/')
    if ($path -eq '') { continue }
    $settings = if ($parts.Count -gt 2) { $parts[2].Trim() } else { '' }
    $note     = if ($parts.Count -gt 3) { $parts[3].Trim() } else { '' }
    # A photo that could not be matched gets a note in column 4 and is not
    # tried again (hashing the big exports is slow). Delete the note to retry.
    if ($settings -eq '' -and $note -eq '' -and (Test-Path $path)) { $todo[$path] = $i }
}
if ($todo.Count -eq 0) { if (-not $Quiet) { Write-Host "  Every photo already has its settings." }; exit 0 }

# ---- index the exports by filename (directory listing only - cheap) ---------
Write-Host "  Looking for $($todo.Count) photo(s) in: $($roots -join ', ')"
$index = @{}
foreach ($r in $roots) {
    $skipPattern = '\\(' + (($skipDirs | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\\'
    Get-ChildItem $r -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
        $_.Extension -match '^\.(jpg|jpeg)$' -and $_.FullName -notmatch $skipPattern
    } | ForEach-Object {
        $k = $_.Name.ToLower()
        if (-not $index.ContainsKey($k)) { $index[$k] = New-Object System.Collections.ArrayList }
        [void]$index[$k].Add($_.FullName)
    }
}

# ---- EXIF helpers ------------------------------------------------------------
function Get-Prop($img, $id) {
    try { return $img.GetPropertyItem($id) } catch { return $null }
}
function Get-Rational($img, $id) {
    $p = Get-Prop $img $id
    if (-not $p -or $p.Value.Length -lt 8) { return $null }
    $num = [BitConverter]::ToUInt32($p.Value, 0); $den = [BitConverter]::ToUInt32($p.Value, 4)
    if ($den -eq 0) { return $null }
    return $num / $den
}
function Get-Short($img, $id) {
    $p = Get-Prop $img $id
    if (-not $p -or $p.Value.Length -lt 2) { return $null }
    return [BitConverter]::ToUInt16($p.Value, 0)
}
function Get-Text($img, $id) {
    $p = Get-Prop $img $id
    if (-not $p) { return $null }
    return ([System.Text.Encoding]::ASCII.GetString($p.Value)).Trim([char]0).Trim()
}
function Format-Shutter($t) {
    if ($null -eq $t -or $t -le 0) { return $null }
    if ($t -ge 1) { return ("{0:0.#}s" -f $t) }
    return ("1/{0}s" -f [math]::Round(1 / $t))
}
function Format-Aperture($f) {
    if ($null -eq $f -or $f -le 0) { return $null }
    return ("f/{0:0.#}" -f $f)
}
function Format-Focal($mm) {
    if ($null -eq $mm -or $mm -le 0) { return $null }
    return ("{0}mm" -f [math]::Round($mm))
}

# ---- perceptual hash: 8x8 grey average hash ---------------------------------
# Two files of the same frame (one shrunk by the optimiser) hash the same;
# a different frame that happens to share the filename does not.
function Get-Hash($path) {
    $img = $null; $small = $null; $g = $null
    try {
        $img = [System.Drawing.Image]::FromFile($path)
        $w = $img.Width; $h = $img.Height
        $small = New-Object System.Drawing.Bitmap 8, 8
        $g = [System.Drawing.Graphics]::FromImage($small)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($img, 0, 0, 8, 8)
        $vals = New-Object double[] 64
        $sum = 0.0
        for ($y = 0; $y -lt 8; $y++) { for ($x = 0; $x -lt 8; $x++) {
            $c = $small.GetPixel($x, $y)
            $v = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
            $vals[$y * 8 + $x] = $v; $sum += $v
        } }
        $avg = $sum / 64
        $bits = New-Object System.Text.StringBuilder
        foreach ($v in $vals) { [void]$bits.Append($(if ($v -ge $avg) { '1' } else { '0' })) }
        return @{ bits = $bits.ToString(); ratio = $w / $h; img = $null }
    } catch { return $null }
    finally { if ($g) { $g.Dispose() }; if ($small) { $small.Dispose() }; if ($img) { $img.Dispose() } }
}
function Get-Distance($a, $b) {
    $d = 0
    for ($i = 0; $i -lt 64; $i++) { if ($a[$i] -ne $b[$i]) { $d++ } }
    return $d
}

# ---- match and fill ----------------------------------------------------------
$filled = 0; $noFile = 0; $noMatch = 0; $noExif = 0
$hints = @()
if (Test-Path $hintsFile) { $hints = @(Get-Content $hintsFile -Encoding UTF8) }
else { $hints = @("# Where each site photo was found in your exports (stays on this PC). path | export folder | date | lens") }

$changed = 0
function Set-Miss($i, $why) {
    $parts = $script:lines[$i] -split '\|'
    $path = $parts[0].Trim(); $caption = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }
    $script:lines[$i] = "$path | $caption |  | $why"
    $script:changed++
}

foreach ($path in @($todo.Keys | Sort-Object)) {
    $i = $todo[$path]
    $name = [IO.Path]::GetFileName($path).ToLower()
    # gallery files carry a numeric order prefix: 012-DSC01234.jpg
    if ($path -like 'images/gallery/*' -and $name -match '^\d{3}-(.+)$') { $name = $matches[1] }
    if (-not $index.ContainsKey($name)) { $noFile++; Set-Miss $i "not in exports"; continue }

    $siteHash = Get-Hash $path
    if (-not $siteHash) { $noFile++; Set-Miss $i "could not read"; continue }

    $best = $null; $bestD = 99
    foreach ($cand in $index[$name]) {
        $h = Get-Hash $cand
        if (-not $h) { continue }
        if ([math]::Abs($h.ratio - $siteHash.ratio) -gt 0.03) { continue }   # a different crop
        $d = Get-Distance $siteHash.bits $h.bits
        if ($d -lt $bestD) { $bestD = $d; $best = $cand }
    }
    if (-not $best -or $bestD -gt 10) { $noMatch++; Set-Miss $i "same name in exports, different frame or crop"; continue }

    $img = $null
    try {
        $img = [System.Drawing.Image]::FromFile($best)
        $shutter = Format-Shutter (Get-Rational $img 0x829A)
        $aperture = Format-Aperture (Get-Rational $img 0x829D)
        $focal = Format-Focal (Get-Rational $img 0x920A)
        $lens = Get-Text $img 0xA434
        $date = Get-Text $img 0x9003
    } catch { $shutter = $null } finally { if ($img) { $img.Dispose() } }

    $settings = @($shutter, $aperture, $focal) | Where-Object { $_ }
    if ($settings.Count -eq 0) { $noExif++; Set-Miss $i "export has no camera data"; continue }

    $day = if ($date -and $date -match '^(\d{4}):(\d{2}):(\d{2})') { "$($matches[1])-$($matches[2])-$($matches[3])" } else { '' }
    $lensShort = if ($lens) { ($lens -replace '\s*F\d.*$', '' -replace '\s*\|.*$', '').Trim() } else { '' }
    $hint = @($day, $lensShort) | Where-Object { $_ }

    $parts = $lines[$i] -split '\|'
    $caption = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }
    $lines[$i] = "$path | $caption | $($settings -join ' ') | $($hint -join ' . ')"
    $hints += "$path | $(Split-Path (Split-Path $best -Parent) -Leaf) | $day | $lens"
    $filled++; $changed++
}

if ($changed -gt 0) {
    Set-Content $captionsFile -Value ($lines -join "`r`n") -Encoding UTF8
    Set-Content $hintsFile -Value ($hints -join "`r`n") -Encoding UTF8
}
Write-Host ("  Settings filled: {0}   not in exports: {1}   same name, different frame: {2}   export has no camera data: {3}" -f $filled, $noFile, $noMatch, $noExif)
if ($filled -gt 0) {
    Write-Host "  Written to captions.txt (settings column). Folder hints: _scripts\caption-hints.txt" -ForegroundColor Green
    exit 2
}
exit 0
