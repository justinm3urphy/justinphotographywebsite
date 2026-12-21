Set-Location (Split-Path $PSScriptRoot -Parent)   # site root is one level up
Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------------------
# Auto-detect projects from the folders inside images\projects.
# (This used to be a hardcoded list, so a new project folder was silently
#  ignored until someone remembered to edit this script.)
# A project is only used if it also has a matching project-<name>.html page.
# ---------------------------------------------------------------------------
$allFolders = @()
if (Test-Path "images\projects") {
    $allFolders = Get-ChildItem "images\projects" -Directory | Select-Object -ExpandProperty Name | Sort-Object
}
$projects = @()
$orphans  = @()
foreach ($folder in $allFolders) {
    if (Test-Path "project-$folder.html") { $projects += $folder } else { $orphans += $folder }
}
if ($projects.Count -eq 0) {
    Write-Host "No projects found. Expected folders in images\projects with matching project-<name>.html pages." -ForegroundColor Yellow
}
if ($orphans.Count -gt 0) {
    Write-Host ""
    Write-Host "NOTE: these image folders have no matching web page, so they were skipped:" -ForegroundColor Yellow
    $orphans | ForEach-Object { Write-Host "        images\projects\$_   (needs project-$_.html)" -ForegroundColor Yellow }
    Write-Host "      Copy an existing project-*.html and rename it to add one." -ForegroundColor Yellow
    Write-Host ""
}

# ---------------------------------------------------------------------------
# Cache of thumbnail dimensions. Emitting width/height on every grid image lets
# the browser reserve the correct space before the photo loads, which is what
# stops the masonry grid jumping around as you scroll.
$script:DimCache = @{}
function Get-ImageDims($relPath) {
    if ($script:DimCache.ContainsKey($relPath)) { return $script:DimCache[$relPath] }
    $dims = $null
    try {
        # .NET accepts forward slashes on Windows, so no separator swap is needed.
        $full = Join-Path (Get-Location) $relPath
        if (Test-Path $full) {
            $img = [System.Drawing.Image]::FromFile($full)
            $dims = @{ w = $img.Width; h = $img.Height }
            $img.Dispose()
        }
    } catch { $dims = $null }
    $script:DimCache[$relPath] = $dims
    return $dims
}
function Get-DimAttrs($relPath) {
    $d = Get-ImageDims $relPath
    if ($d) { return (" width=`"" + $d.w + "`" height=`"" + $d.h + "`"") }
    return ""
}

# Aspect ratio as a CSS variable. The grid lays photos out in justified rows
# (styles.css .gallery-masonry) and needs each tile's width/height to do it.
function Get-RatioStyle($relPath) {
    $d = Get-ImageDims $relPath
    if ($d -and $d.h -gt 0) { return (" style=`"--r: " + [math]::Round($d.w / $d.h, 3).ToString([cultureinfo]::InvariantCulture) + "`"") }
    return ""
}

# The first grid photo on a page is its Largest Contentful Paint. Marking it
# lazy tells the browser to fetch it *last*, which is what Core Web Vitals
# measures. First photo: high priority. Next three: normal. The rest: lazy.
function Get-LoadAttrs($n) {
    if ($n -eq 0) { return " fetchpriority=`"high`"" }
    if ($n -lt 4) { return "" }
    return " loading=`"lazy`""
}

# Cover photos for a project's tile on the home page and projects.html.
# If images\projects\<name>\cover\ exists and has photos, only those are used -
# that is how to choose which photos are good enough to be a cover. Otherwise
# every photo in 4x5 is eligible.
function Get-CoverPaths($p) {
    $paths = @()
    foreach ($sub in @("cover", "4x5")) {
        if (Test-Path "images\projects\$p\$sub") {
            $files = Get-ChildItem -Path "images\projects\$p\$sub" -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" }
            if ($files.Count -gt 0) {
                # Tiles show the 1000 px thumbnail (Make-Thumbnails), never the 2000 px original.
                $paths = @($files | ForEach-Object {
                    if (Test-Path "images\projects\$p\$sub\thumbs\$($_.Name)") { "images/projects/$p/$sub/thumbs/" + $_.Name } else { "images/projects/$p/$sub/" + $_.Name }
                })
                break
            }
        }
    }
    return $paths
}

# Tile <img> with a build-time pick as src plus the full list in data-covers.
# The inline script emitted by Get-CoverRotator swaps src on every page load.
# Grid images are loading="lazy", which the preload scanner skips, so the swap
# happens before any fetch - one download per tile, not two.
function Get-CoverImgTag($covers, $alt) {
    $src = "images/main_page/background/MSP06558-Edit.jpg"
    $attr = ""
    if ($covers.Count -gt 0) { $src = $covers | Get-Random }
    if ($covers.Count -gt 1) { $attr = " data-covers=`"" + ($covers -join "|") + "`"" }
    return "<img src=`"$src`"$attr alt=`"$alt album cover`" loading=`"lazy`">"
}
function Get-CoverRotator() {
    return '<script>document.querySelectorAll("[data-covers]").forEach(function(i){var l=i.dataset.covers.split("|");i.src=l[Math.floor(Math.random()*l.length)]})</script>'
}

function Get-ProjectTitle($p) {
    if ($p -eq "f1") { return "Formula 1" }
    if ($p -eq "commission") { return "client work" }   # file and folder keep the old name, so no URL breaks
    return ($p -replace "_", " ")
}

# ---------------------------------------------------------------------------
# Captions. captions.txt in the site root, one photo per line:
#     images/projects/f1/4x5/DSC00901.jpg | Marina Bay, Saturday night | 1/30s f/4 200mm
# The caption becomes the photo's alt text and shows under it in the viewer;
# the settings (third column) show beside it. Both optional. Every photo the
# grids use is appended to the file at the end of the build if it isn't
# listed yet, so the file is always a complete list to fill in.
# ---------------------------------------------------------------------------
$script:Captions = @{}
$script:CaptionOrder = New-Object System.Collections.ArrayList
if (Test-Path "captions.txt") {
    foreach ($line in (Get-Content "captions.txt" -Encoding UTF8)) {
        if ($line -match '^\s*(#|$)') { continue }
        $parts = $line -split '\|'
        $path = $parts[0].Trim().Replace('\', '/')
        if ($path -eq '') { continue }
        $cap  = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }
        $meta = if ($parts.Count -gt 2) { $parts[2].Trim() } else { '' }
        $script:Captions[$path] = @{ caption = $cap; meta = $meta }
    }
}
function Esc-Attr($s) {
    return $s.Replace('&', '&amp;').Replace('"', '&quot;').Replace('<', '&lt;').Replace('>', '&gt;')
}
# alt="..." for a grid photo, plus data-caption / data-meta when captions.txt has them.
function Get-CaptionAttrs($full, $fallbackAlt) {
    [void]$script:CaptionOrder.Add($full)
    $alt = $fallbackAlt
    $extra = ""
    if ($script:Captions.ContainsKey($full)) {
        $c = $script:Captions[$full]
        if ($c.caption -ne '') { $alt = $c.caption; $extra += " data-caption=`"$(Esc-Attr $c.caption)`"" }
        if ($c.meta -ne '')    { $extra += " data-meta=`"$(Esc-Attr $c.meta)`"" }
    }
    return " alt=`"$(Esc-Attr $alt)`"$extra"
}
function Sync-CaptionsFile {
    $lines = @()
    if (Test-Path "captions.txt") {
        $lines = @(Get-Content "captions.txt" -Encoding UTF8)
    } else {
        $lines = @(
            "# ============================================================",
            "#  PHOTO CAPTIONS",
            "# ============================================================",
            "#",
            "#  One photo per line:   path | caption | settings",
            "#",
            "#    caption   shows under the photo in the viewer and becomes its",
            "#              alt text (what Google and screen readers see).",
            "#              'Marina Bay, Singapore GP 2026' beats 'f1 detail'.",
            "#    settings  optional, shows beside it:  1/30s f/4 200mm",
            "#",
            "#  Both can be left blank. Keep the path as it is. Lines starting",
            "#  with # are notes. New photos are added here by UPDATE WEBSITE.bat.",
            "# ============================================================"
        )
    }
    $existing = @{}
    foreach ($l in $lines) {
        if ($l -match '^\s*([^#|][^|]*)\|') { $existing[$matches[1].Trim().Replace('\', '/')] = $true }
        elseif ($l -match '^\s*([^#|]\S*)\s*$') { $existing[$matches[1].Trim().Replace('\', '/')] = $true }
    }
    $new = @($script:CaptionOrder | Select-Object -Unique | Where-Object { -not $existing.ContainsKey($_) })
    if ($new.Count -eq 0) { return }
    $group = ""
    foreach ($p in $new) {
        $g = ($p -split '/')[2]   # images/projects/<album>/... or images/gallery/...
        if ($g -eq 'gallery' -or $p -like 'images/gallery/*') { $g = 'gallery' }
        if ($g -ne $group) { $group = $g; $lines += ""; $lines += "# --- $group ---" }
        $lines += "$p | | "
    }
    Set-Content "captions.txt" -Value ($lines -join "`r`n") -Encoding UTF8
    Write-Host "captions.txt: $($new.Count) photo(s) added - open it to write captions."
}

# ---------------------------------------------------------------------------
# Shoots. shoots.txt (site root) groups an album's photos into named shoots,
# each with a date and a short write-up:
#
#     [lotus-cup]
#     album  = automotive
#     title  = Lotus Cup
#     date   = Mar 2026
#     text   = A few sentences about the day.
#     photos = MSP09107(1).jpg, MSP01560.jpg
#
# Photos are listed by file name, in the order they should appear. Anything in
# the album that no shoot lists goes in a "More" section at the end. An album
# with no shoots in the file stays one plain grid. The writing lives there, not
# in content.txt, because these sections are regenerated on every build.
# ---------------------------------------------------------------------------
$script:ShootList = New-Object System.Collections.ArrayList
if (Test-Path "shoots.txt") {
    $cur = $null
    foreach ($line in (Get-Content "shoots.txt" -Encoding UTF8)) {
        if ($line -match '^\s*(#|$)') { continue }
        if ($line -match '^\s*\[([A-Za-z0-9_-]+)\]\s*$') {
            $cur = @{ slug = $matches[1].ToLower(); album = ''; title = ''; date = ''; text = ''; photos = @() }
            [void]$script:ShootList.Add($cur)
            continue
        }
        if ($cur -and $line -match '^\s*(album|title|date|text|photos)\s*=\s*(.*)$') {
            $k = $matches[1]; $v = $matches[2].Trim()
            if ($k -eq 'photos') { $cur.photos += @($v -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }) }
            else { $cur[$k] = $v }
        }
    }
}

function Get-PhotoTile($ph, $alt, $n) {
    return "            <div class=`"gallery-photo reveal`"$(Get-RatioStyle $ph.thumb)><img src=`"$($ph.thumb)`" data-full=`"$($ph.full)`"$(Get-CaptionAttrs $ph.full $alt)$(Get-LoadAttrs $n) decoding=`"async`"$(Get-DimAttrs $ph.thumb)></div>`r`n"
}

# The whole gallery area of an album page, between the SHOOTS markers.
function Get-GalleryBlock($p) {
    $photos = @()
    foreach ($fmt in @("4x5", "5x4", "16x9")) {
        $dir = "images\projects\$p\$fmt"
        if (-not (Test-Path $dir)) { continue }
        foreach ($img in (Get-ChildItem -Path $dir -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" })) {
            $full  = "images/projects/$p/$fmt/" + $img.Name
            $thumb = if (Test-Path "$dir\thumbs\$($img.Name)") { "images/projects/$p/$fmt/thumbs/" + $img.Name } else { $full }
            $photos += @{ name = $img.Name; full = $full; thumb = $thumb }
        }
    }
    $shoots = @($script:ShootList | Where-Object { $_.album -eq $p })
    $n = 0

    if ($shoots.Count -eq 0) {
        $tiles = ""
        foreach ($ph in $photos) { $tiles += Get-PhotoTile $ph "$(Get-ProjectTitle $p) photograph by Justin Tang" $n; $n++ }
        if ($tiles -eq "") { $tiles = "            <!-- No images uploaded here yet -->`r`n" }
        return "    <section class=`"container`" style=`"padding-top: 0;`">`r`n        <div class=`"gallery-masonry`">`r`n$tiles        </div>`r`n    </section>`r`n"
    }

    $byName = @{}
    foreach ($ph in $photos) { if (-not $byName.ContainsKey($ph.name)) { $byName[$ph.name] = $ph } }
    $used = @{}
    $sections = @()   # each: slug, title, date, text, photos
    foreach ($s in $shoots) {
        $list = @()
        foreach ($name in $s.photos) {
            if (-not $byName.ContainsKey($name)) { Write-Host "WARNING: shoots.txt [$($s.slug)] lists $name but it is not in images\projects\$p" -ForegroundColor Yellow; continue }
            if ($used.ContainsKey($name)) { Write-Host "WARNING: shoots.txt lists $name in more than one shoot - kept in the first" -ForegroundColor Yellow; continue }
            $used[$name] = $true
            $list += $byName[$name]
        }
        if ($list.Count -eq 0) { Write-Host "WARNING: shoots.txt [$($s.slug)] has no photos in $p - skipped" -ForegroundColor Yellow; continue }
        $sections += @{ slug = $s.slug; title = $s.title; date = $s.date; text = $s.text; photos = $list }
    }
    $rest = @($photos | Where-Object { -not $used.ContainsKey($_.name) })
    if ($rest.Count -gt 0) { $sections += @{ slug = 'more'; title = 'More'; date = ''; text = ''; photos = $rest } }

    $html = ""
    if ($sections.Count -gt 1) {
        $html += "    <nav class=`"container shoot-nav`" aria-label=`"Shoots in this album`">`r`n        <ul>`r`n"
        foreach ($sec in $sections) { $html += "            <li><a href=`"#$($sec.slug)`">$(Esc-Attr $sec.title)</a></li>`r`n" }
        $html += "        </ul>`r`n    </nav>`r`n"
    }
    foreach ($sec in $sections) {
        $count = "$($sec.photos.Count) photo" + $(if ($sec.photos.Count -ne 1) { "s" } else { "" })
        $meta = if ($sec.date -ne '') { "$(Esc-Attr $sec.date) &middot; $count" } else { $count }
        $html += "    <section class=`"container shoot`" id=`"$($sec.slug)`" data-title=`"$(Esc-Attr $sec.title)`">`r`n"
        $html += "        <header class=`"shoot-head reveal`">`r`n"
        $html += "            <p class=`"shoot-meta`">$meta</p>`r`n"
        $html += "            <h2 class=`"shoot-title`">$(Esc-Attr $sec.title)</h2>`r`n"
        if ($sec.text -ne '') { $html += "            <p class=`"shoot-text`">$(Esc-Attr $sec.text)</p>`r`n" }
        $html += "        </header>`r`n        <div class=`"gallery-masonry`">`r`n"
        $lead = if ($sec.slug -eq 'more') { "" } else { "$($sec.title), " }
        foreach ($ph in $sec.photos) { $html += Get-PhotoTile $ph "$lead$(Get-ProjectTitle $p) photograph by Justin Tang" $n; $n++ }
        $html += "        </div>`r`n    </section>`r`n"
    }
    return $html
}

function Write-Page($Path,$Text) {
    # Trim every trailing newline, then add back exactly one.
    # Set-Content used to append a newline on top of the one already there,
    # so every build silently grew each page by one blank line.
    $Text = $Text.TrimEnd([char]13,[char]10) + [char]13 + [char]10
    Set-Content -Path $Path -Value $Text -Encoding UTF8 -NoNewline
}

# Read the projects.html wording from content.txt (via content.projects.txt).
# This page is fully regenerated below, so its text CANNOT live in the HTML -
# it would be wiped on every sync. Edit it in content.txt instead, then run
# Update-Text.bat, then run this.
# ---------------------------------------------------------------------------
$projectsTitle  = "projects"
$projectsIntro  = "A collection of editorial pieces, and deep dives into specific visual stories."
$footerTagline  = "Let's work together"
$footerEmail    = "justintangapple@gmail.com"
$footerCopy     = "&copy; 2026 Justin Tang"
$footerBuilt    = "Built with Google Antigravity"

if (Test-Path "$PSScriptRoot\content.projects.txt") {
    foreach ($line in (Get-Content "$PSScriptRoot\content.projects.txt" -Encoding UTF8)) {
        if ($line -match '^\s*#') { continue }
        if ($line -match '^\s*projects\.title\s*=\s*(.+)$')       { $projectsTitle = $matches[1].Trim() }
        if ($line -match '^\s*projects\.intro\s*=\s*(.+)$')       { $projectsIntro = $matches[1].Trim() }
        if ($line -match '^\s*site\.footer_tagline\s*=\s*(.+)$')  { $footerTagline = $matches[1].Trim() }
        if ($line -match '^\s*site\.email\s*=\s*(.+)$')           { $footerEmail   = $matches[1].Trim() }
        if ($line -match '^\s*site\.copyright\s*=\s*(.+)$')       { $footerCopy    = $matches[1].Trim() }
        if ($line -match '^\s*site\.built_with\s*=\s*(.+)$')      { $footerBuilt   = $matches[1].Trim() }
    }
    Write-Host "Using projects.html wording from content.projects.txt"
} else {
    Write-Host "content.projects.txt not found - using built-in default wording."
    Write-Host "  (Run Update-Text.bat first if you've edited content.txt)"
}

Write-Host "Syncing website images..."

# 1. Update Project Pages (Banners and Gallery Masonry)
foreach ($p in $projects) {
    $file = "project-${p}.html"
    
    if (Test-Path $file) {
        # --- Banners ---
        $bannerImgs = @()
        if (Test-Path "images\projects\$p\banner") {
            $bannerImgs = Get-ChildItem -Path "images\projects\$p\banner" -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" }
        }
        
        # Pick the banner at build time and write it onto the hero tag as an inline
        # style, so the browser discovers it while parsing instead of after
        # DOMContentLoaded. (No project page has a <style> block, so the old
        # "inject CSS" step here never did anything.)
        $heroTag = '<section class="project-hero">'
        $ogImage = $null
        if ($bannerImgs.Count -gt 0) {
            $chosen = $bannerImgs | Get-Random
            $heroTag = '<section class="project-hero" style="background-image: url(''images/projects/' + $p + '/banner/' + $chosen.Name + ''')">'
            $ogImage = "https://cogroup.studio/images/projects/$p/banner/" + $chosen.Name
        }

        $content = Get-Content $file -Raw -Encoding UTF8

        # Banner: replace the hero tag whatever style it currently carries, and
        # make it the album's share image (every page used to share the same one).
        $content = $content -replace '<section class="project-hero"[^>]*>', $heroTag
        if ($ogImage) {
            $content = $content -replace '<meta property="og:image" content="[^"]*">', ('<meta property="og:image" content="' + $ogImage + '">')
        }

        # --- Gallery: one plain grid, or the shoots from shoots.txt ---
        $galleryBlock = "<!-- SHOOTS:START (written by UPDATE WEBSITE.bat from shoots.txt - edit that file, not this block) -->`r`n" + (Get-GalleryBlock $p) + "    <!-- SHOOTS:END -->"
        $m = [regex]::Match($content, '(?s)<!-- SHOOTS:START.*?<!-- SHOOTS:END -->')
        if (-not $m.Success) {
            # First run on a page that has not been marked yet: take over the old plain grid.
            $m = [regex]::Match($content, '(?s)<section class="container" style="padding-top: 0;">\s*<div class="gallery-masonry">.*?</div>\s*</section>')
        }
        if ($m.Success) {
            $content = $content.Substring(0, $m.Index) + $galleryBlock + $content.Substring($m.Index + $m.Length)
        } else {
            Write-Host "WARNING: could not find the gallery on $file - photos not synced" -ForegroundColor Yellow
        }

        # --- "Next album" link in the enquire box: the albums cycle in folder order ---
        $idx = [array]::IndexOf($projects, $p)
        $nextP = $projects[($idx + 1) % $projects.Count]
        $nextTitle = (Get-ProjectTitle $nextP).ToLower()
        $content = $content -replace '<a href="[^"]*" class="btn btn-ghost album-cta-next">.*?</a>', ('<a href="project-' + $nextP + '.html" class="btn btn-ghost album-cta-next">Next: <span>' + $nextTitle + '</span> &rarr;</a>')

        Write-Page $file $content
    }
}

# 2. Update projects.html Thumbnails
$projectsHtmlStr = ""

foreach ($p in $projects) {
    $title = Get-ProjectTitle $p
    $link = "project-${p}.html"
    
    $coverImg = Get-CoverImgTag (Get-CoverPaths $p) $title

    $projectsHtmlStr += @"
            <a href="$link" class="work-item medium reveal" id="thumb-$p">
                $coverImg
                <div class="work-caption">
                    <h2>$title</h2>
                    <span>view &rarr;</span>
                </div>
            </a>

"@
}

$projectsContent = @"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="description" content="Longer bodies of work, grouped by what they were for. Automotive, aviation, concerts, food and client work.">
    <title>Projects — Justin Tang Photography, Singapore</title>
    <link rel="preload" href="fonts/inter-latin.woff2" as="font" type="font/woff2" crossorigin>
    <link rel="stylesheet" href="styles.css">
    <link rel="icon" href="favicon.svg" type="image/svg+xml">
    <link rel="apple-touch-icon" href="apple-touch-icon.png">
    <meta name="theme-color" content="#121212">
    <link rel="canonical" href="https://cogroup.studio/projects.html">
    <noscript><style>.reveal{opacity:1;translate:none}</style></noscript>
    <meta property="og:title" content="Projects — Justin Tang">
    <meta property="og:description" content="Longer bodies of work, grouped by what they were for. Automotive, aviation, concerts, food and client work.">
    <meta property="og:image" content="https://cogroup.studio/images/main_page/background/MSP08212.jpg">
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="Justin Tang Photography">
    <meta property="og:url" content="https://cogroup.studio/projects.html">
    <meta name="twitter:card" content="summary_large_image">
</head>
<body style="background-color: var(--bg-primary);">
    <a class="skip-link" href="#contact">Skip to contact</a>
    <!-- Navigation -->
    <nav class="navbar" aria-label="Primary">
        <div class="logo">
            <a href="index.html">jt.</a>
        </div>
        <ul class="nav-menu">
            <li><a href="projects.html" class="nav-link" style="opacity: 0.6;">projects</a></li>
            <li><a href="gallery.html" class="nav-link">gallery</a></li>
            <li><a href="meetme.html" class="nav-link">meet me</a></li>
            <li><a href="#contact" class="nav-link">contact</a></li>
        </ul>
    </nav>
    <main>

    <!-- Projects Header -->
    <section class="container page-header">
        <h1 class="huge-text reveal">$projectsTitle</h1>
        <p class="reveal">$projectsIntro</p>
    </section>

    <!-- Projects List -->
    <section class="container" style="padding-top: 0; padding-bottom: 10vh;">
        <div class="works-grid">
$projectsHtmlStr
            $(Get-CoverRotator)
        </div>
    </section>
    </main>

    <!-- Footer -->
    <footer id="contact">
        <div class="footer-content">
            <div>
                <p style="color: rgba(255,255,255,0.7); margin-bottom: 1rem;"><!--T:site.footer_tagline-->$footerTagline<!--/T--></p>
                <a href="mailto:$footerEmail" class="footer-email"><!--T:site.email-->$footerEmail<!--/T--></a>
            </div>
            <div class="footer-socials" style="display: flex; flex-direction: column; gap: 0.5rem; text-align: right;">
                <a href="https://www.instagram.com/just.in02/" target="_blank" rel="noopener" style="color: rgba(255,255,255,0.7); font-size: 0.875rem;">Main Instagram &#8599;</a>
                <a href="https://www.instagram.com/airbornearchives/" target="_blank" rel="noopener" style="color: rgba(255,255,255,0.7); font-size: 0.875rem;">Aviation Instagram &#8599;</a>
                <a href="https://www.linkedin.com/in/justin-tang-kai-yuan/" target="_blank" rel="noopener" style="color: rgba(255,255,255,0.7); font-size: 0.875rem;">LinkedIn &#8599;</a>
            </div>
        </div>
        <div class="footer-bottom">
            <span><!--T:site.copyright-->$footerCopy<!--/T--></span>
            <span><!--T:site.built_with-->$footerBuilt<!--/T--></span>
        </div>
    </footer>

    <script src="script.js"></script>

    <!-- Mobile Navigation -->
    <nav class="mobile-nav" aria-label="Mobile">
        <a href="index.html">
            <span class="mobile-nav-icon">⌂</span>
            home
        </a>
        <a href="projects.html">
            <span class="mobile-nav-icon">▦</span>
            projects
        </a>
        <a href="gallery.html">
            <span class="mobile-nav-icon">◱</span>
            gallery
        </a>
        <a href="meetme.html">
            <span class="mobile-nav-icon">☺</span>
            meet me
        </a>
    </nav>
</body>
</html>
"@
Write-Page "projects.html" $projectsContent

# 3. Update Master Gallery Page
# The gallery is images\gallery only - hand-picked single frames. It used to
# also pour every project photo in, which made it a 210-photo duplicate of the
# albums. Formats are merged and sorted by filename, so a numeric prefix
# (01-, 02-, ...) sets the order.
$htmlStrGallery = ""
$n = 0
$galleryFiles = @()
foreach ($fmt in @("4x5", "5x4", "16x9")) {
    if (Test-Path "images\gallery\$fmt") {
        $galleryFiles += Get-ChildItem -Path "images\gallery\$fmt" -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" }
    }
}
foreach ($img in ($galleryFiles | Sort-Object Name)) {
    $fmt   = $img.Directory.Name
    $full  = "images/gallery/$fmt/" + $img.Name
    $thumb = if (Test-Path "images\gallery\$fmt\thumbs\$($img.Name)") { "images/gallery/$fmt/thumbs/" + $img.Name } else { $full }
    $htmlStrGallery += "            <div class=`"gallery-photo reveal`"$(Get-RatioStyle $thumb)><img src=`"$thumb`" data-full=`"$full`"$(Get-CaptionAttrs $full "Photograph by Justin Tang")$(Get-LoadAttrs $n) decoding=`"async`"$(Get-DimAttrs $thumb)></div>`r`n"
    $n++
}

$fileGallery = "gallery.html"
if (Test-Path $fileGallery) {
    $content = Get-Content $fileGallery -Raw -Encoding UTF8
    $pattern = "(?s)<div class=`"gallery-masonry`">.*?</div>\s*</section>"
    if ($htmlStrGallery -eq "") {
        $htmlStrGallery = "            <!-- No images uploaded here yet -->`r`n"
    }
    $replacement = "<div class=`"gallery-masonry`">`r`n$htmlStrGallery        </div>`r`n    </section>"
    $newContent = $content -replace $pattern, $replacement
    Write-Page $fileGallery $newContent
}

# 4. UPDATE INDEX.HTML HERO AND SELECTED WORKS
if (Test-Path "index.html") {
    $indexContent = Get-Content "index.html" -Raw -Encoding UTF8
    
    # Hero image rotation
    $heroImgs = @()
    if (Test-Path "images\main_page\background") {
        $heroImgs = Get-ChildItem -Path "images\main_page\background" -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" }
    }
    if ($heroImgs.Count -gt 0) {
        $randomHero = $heroImgs | Get-Random
        $heroPath = "images/main_page/background/" + $randomHero.Name
        # Match ANY current src/alt - the old pattern hard-coded "images/hero/" and
        # alt="Justin Photography", neither of which the file actually contains, so
        # the hero never rotated. Anchored on id="hero-img", which is unique.
        $heroPattern = '<img src="[^"]*" alt="[^"]*" class="hero-image" id="hero-img"[^>]*>'
        if ($indexContent -match $heroPattern) {
            $indexContent = $indexContent -replace $heroPattern, "<img src=`"$heroPath`" alt=`"Featured photograph by Justin Tang`" class=`"hero-image`" id=`"hero-img`" fetchpriority=`"high`" decoding=`"async`">"
            Write-Host "Hero image set to: $($randomHero.Name)"
        } else {
            Write-Host "WARNING: could not find the hero image tag in index.html - hero not rotated." -ForegroundColor Yellow
        }
    }
    
    # Hero index: one entry per album, with a cover photo (the 2000 px
    # original - it fills the viewport on hover) for the crossfade. Falls
    # back to the banner; with neither, the entry is a plain link.
    $heroIndex = ""
    for ($i = 0; $i -lt $projects.Count; $i++) {
        $p = $projects[$i]
        $frame = $null
        foreach ($sub in @("cover", "banner")) {
            if (Test-Path "images\projects\$p\$sub") {
                $files = @(Get-ChildItem -Path "images\projects\$p\$sub" -File | Where-Object { $_.Extension -match "\.(jpg|jpeg|png|webp)$" })
                if ($files.Count -gt 0) { $frame = "images/projects/$p/$sub/" + ($files | Get-Random).Name; break }
            }
        }
        $frameAttr = if ($frame) { " data-frame=`"$frame`"" } else { "" }
        $num = "{0:00}" -f ($i + 1)
        $heroIndex += "                <li><a href=`"project-$p.html`"$frameAttr><span class=`"hero-index-n`">$num</span>$((Get-ProjectTitle $p).ToLower())</a></li>`r`n"
    }
    $heroPattern = '(?s)<ol class="hero-index"[^>]*>.*?</ol>'
    if ($indexContent -match $heroPattern) {
        $indexContent = $indexContent -replace $heroPattern, "<ol class=`"hero-index`" aria-label=`"Albums`">`r`n$heroIndex            </ol>"
    } else {
        Write-Host "WARNING: could not find <ol class=`"hero-index`"> in index.html - album list not refreshed." -ForegroundColor Yellow
    }

    # Selected Works Dynamic Generation
    # Never ask for more projects than exist - Get-Random -Count 5 with fewer
    # than 5 projects returned a short list, and the loop below then emitted
    # <a href="project-.html"> dead links (or crashed on .Substring).
    $slots = [Math]::Min(5, $projects.Count)
    $shuffledProjects = @($projects | Get-Random -Count $slots)
    $worksHtml = ""
    
    for ($i=0; $i -lt $slots; $i++) {
        $p = $shuffledProjects[$i]
        
        $title = Get-ProjectTitle $p
        $title = $title.Substring(0,1).ToUpper() + $title.Substring(1)
        $link = "project-${p}.html"
        
        $coverImg = Get-CoverImgTag (Get-CoverPaths $p) $title
        $style = "bento-item"

        $worksHtml += @"
            <a href="$link" class="$style reveal">
                $coverImg
                <div class="work-caption">
                    <h3>$title</h3>
                    <span>View Project &rarr;</span>
                </div>
            </a>
"@
        if ($i -ne ($slots-1)) { $worksHtml += "`r`n" }
    }
    
    $pattern = "(?s)<div class=`"works-grid`">.*?</div>\s*</section>"
    if ($indexContent -notmatch "<div class=`"works-grid`">") {
        $pattern = "(?s)<div class=`"bento-grid`">.*?</div>\s*</section>"
    }
    $replacement = "<div class=`"bento-grid`">`r`n$worksHtml`r`n            $(Get-CoverRotator)`r`n        </div>`r`n    </section>"
    
    $indexContent = $indexContent -replace $pattern, $replacement
    Write-Page "index.html" $indexContent
}

# 5. GEAR SECTION ON MEETME.HTML
# Each <li class="gear-item" data-gear="<slug>"> shows images\gear\<slug>.jpg
# (or .png / .webp). An item with no photo is hidden; with no photos at all the
# whole section is hidden. So the page can be published before the gear has
# been photographed, and the section appears by itself when the files arrive.
$fileMeet = "meetme.html"
if (Test-Path $fileMeet) {
    $meet = Get-Content $fileMeet -Raw -Encoding UTF8
    $meetOrig = $meet

    # slug -> display name, for the alt text
    $gearNames = @{}
    foreach ($m in [regex]::Matches($meet, '<!--T:gear\.([^.]+)\.name-->(.*?)<!--/T-->')) {
        $gearNames[$m.Groups[1].Value] = ($m.Groups[2].Value -replace '<[^>]+>', '')
    }

    $script:gearShown = 0
    $script:gearTotal = 0
    $itemPattern = '(?s)<li class="gear-item" data-gear="([^"]+)"( hidden)?>(\s*)<div class="gear-visual">.*?</div>'
    $meet = [regex]::Replace($meet, $itemPattern, {
        param($m)
        $slug = $m.Groups[1].Value
        $ws   = $m.Groups[3].Value
        $script:gearTotal++
        $photo = $null
        foreach ($ext in @("jpg", "jpeg", "png", "webp")) {
            if (Test-Path "images\gear\$slug.$ext") { $photo = "images/gear/$slug.$ext"; break }
        }
        if ($photo) {
            $script:gearShown++
            $alt = if ($gearNames.ContainsKey($slug)) { $gearNames[$slug] } else { $slug }
            return "<li class=`"gear-item`" data-gear=`"$slug`">$ws<div class=`"gear-visual`"><img src=`"$photo`" alt=`"$alt`" loading=`"lazy`" decoding=`"async`"$(Get-DimAttrs $photo)></div>"
        }
        return "<li class=`"gear-item`" data-gear=`"$slug`" hidden>$ws<div class=`"gear-visual`"><!-- no photo yet: add images\gear\$slug.jpg --></div>"
    })

    if ($script:gearShown -gt 0) {
        $meet = $meet -replace '<section class="gear" id="gear" hidden>', '<section class="gear" id="gear">'
    } else {
        $meet = $meet -replace '<section class="gear" id="gear">', '<section class="gear" id="gear" hidden>'
    }

    if ($meet -ne $meetOrig) { Write-Page $fileMeet $meet }
    if ($script:gearTotal -gt 0) {
        if ($script:gearShown -eq 0) {
            Write-Host "Gear section: hidden - no photos in images\gear yet (see README, 'TO ADD YOUR GEAR PHOTOS')"
        } else {
            Write-Host "Gear section: $($script:gearShown) of $($script:gearTotal) items have a photo in images\gear"
        }
    }
}

Sync-CaptionsFile

Write-Host "Sync Complete! All HTML files updated."







