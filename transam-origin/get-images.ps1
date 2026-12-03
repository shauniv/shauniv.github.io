# Downloads the 14 photos used by index.html from shaunrideshis.bike into .\images
# strip=all asks WordPress's image CDN to remove camera and GPS metadata from each JPEG.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$dir = Join-Path $PSScriptRoot 'images'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$base = 'https://i0.wp.com/shaunrideshis.bike/wp-content/uploads/2026/10/'
$files = @(
  'murraywildcat.jpg',
  'hiawatha.jpg',
  'davein2014.jpg',
  'goldenwesthotel.jpg',
  'crystalts.jpg',
  'myschwinn.jpg',
  'texasstreetapartment.jpg',
  '1982trek.jpg',
  'seaportvillage.jpg',
  'novara.jpg',
  'surly.jpg',
  'wristband.jpg',
  'n9vrso_bikeside.jpg',
  '40010024.jpg'
)
foreach ($f in $files) {
  Write-Host "Downloading $f"
  Invoke-WebRequest -UseBasicParsing -Uri ($base + $f + '?strip=all&ssl=1') -OutFile (Join-Path $dir $f)
}
Write-Host "Done: $($files.Count) photos saved to $dir"
