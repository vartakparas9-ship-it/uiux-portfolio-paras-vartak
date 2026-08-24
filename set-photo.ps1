# Embeds your photo directly into index.html as a base64 data URI,
# so the page stays a single self-contained file (works when emailed,
# uploaded, or published as a live artifact).
#
# Usage:
#   .\set-photo.ps1 -Photo "D:\path\to\your-photo.jpg"

param(
    [Parameter(Mandatory = $true)]
    [string]$Photo,

    [string]$Page = (Join-Path $PSScriptRoot 'index.html')
)

if (-not (Test-Path -LiteralPath $Photo)) { throw "Photo not found: $Photo" }
if (-not (Test-Path -LiteralPath $Page))  { throw "Page not found: $Page" }

$bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Photo))

# Sniff the real format from the magic bytes — file extensions lie
# (this photo arrived as a WebP named .png).
$sig = ($bytes[0..11] | ForEach-Object { $_.ToString('X2') }) -join ''
$mime =
    if     ($sig.StartsWith('FFD8FF'))                                   { 'image/jpeg' }
    elseif ($sig.StartsWith('89504E470D0A1A0A'))                         { 'image/png'  }
    elseif ($sig.StartsWith('52494646') -and $sig.Substring(16,8) -eq '57454250') { 'image/webp' }
    else   { throw "Unrecognised image format (bytes: $($sig.Substring(0,12))). Use JPEG, PNG or WebP." }
$dataUri = "data:$mime;base64," + [System.Convert]::ToBase64String($bytes)

$html = Get-Content -LiteralPath $Page -Raw -Encoding UTF8
$pattern = '(?s)(id="profile-photo".*?src=")[^"]*(")'

if ($html -notmatch $pattern) { throw "Could not find the profile photo tag in $Page" }

# Backup once, then rewrite the src in place.
$backup = "$Page.bak"
if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $Page -Destination $backup }

$updated = [regex]::Replace(
    $html,
    $pattern,
    { param($m) $m.Groups[1].Value + $dataUri + $m.Groups[2].Value }
)

$updated | Out-File -FilePath $Page -Encoding utf8

$kb = [math]::Round($bytes.Length / 1KB)
Write-Output "Embedded $kb KB photo into $Page (backup at $backup)"
