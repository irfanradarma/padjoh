$ErrorActionPreference = 'Stop'
$portalRoot = (Resolve-Path '..\Audit SI').Path
$reviewDir = Join-Path (Get-Location) 'tmp\lesson-style-review'
$imagesDir = Join-Path $portalRoot 'Slides\ganjil2026\images'
New-Item -ItemType Directory -Force $reviewDir,$imagesDir | Out-Null
$powerpoint = New-Object -ComObject PowerPoint.Application
try {
    $source = $powerpoint.Presentations.Open((Join-Path $portalRoot 'Slides\2026\01 - IT Governance Concept.pptx'), -1, 0, 0)
    try {
        $source.Slides.Item(7).Export((Join-Path $reviewDir 'agenda-before.png'), 'PNG', 1920, 1080)
        $source.Slides.Item(1).Export((Join-Path $reviewDir 'cover-before.png'), 'PNG', 1920, 1080)
    } finally { $source.Close() }
    $updated = $powerpoint.Presentations.Open((Join-Path $portalRoot 'Slides\ganjil2026\01 - IT Governance Concept.pptx'), -1, 0, 0)
    try {
        for ($slideIndex = 1; $slideIndex -le $updated.Slides.Count; $slideIndex++) {
            $updated.Slides.Item($slideIndex).Export((Join-Path $imagesDir ('slide-{0:d2}.png' -f $slideIndex)), 'PNG', 1920, 1080)
        }
        Write-Output ('Exported {0} original-format slides.' -f $updated.Slides.Count)
    } finally { $updated.Close() }
} finally { $powerpoint.Quit(); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($powerpoint) }
