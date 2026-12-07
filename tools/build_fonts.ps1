# Build Japanese-augmented fonts from the user's own SteamWorld Dig 2 files.
#   -GameDir : game folder (only read). .fnt files are read from Bundle\data01.impak,
#              .png atlases from Bundle\Fonts.
#   -OutDir  : where to write the new .fnt/.png files
#   -Charset : UTF-8 text file listing the characters to add
#   -FontFile: TrueType font used to draw the Japanese glyphs
param([Parameter(Mandatory)][string]$GameDir,
      [Parameter(Mandatory)][string]$OutDir,
      [Parameter(Mandatory)][string]$Charset,
      [Parameter(Mandatory)][string]$FontFile,
      [string]$FontFamily = 'BIZ UDPGothic',
      [string]$PngDir = '')   # original atlases; default <GameDir>\Bundle\Fonts
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Load-Bfnt.ps1')
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function C([string]$hex, [int]$a = 255) {
  [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($hex.Substring(0, 2), 16), [Convert]::ToInt32($hex.Substring(2, 2), 16), [Convert]::ToInt32($hex.Substring(4, 2), 16))
}

# Per-font look, measured from the original atlases.
#   Ref   : glyph used to find the body height and baseline
#   Scale : em size relative to the body height of Ref
#   Fill/Outline/OutlineWidth/Shadow/SDX/SDY/Glow/GlowR : drawing style (null = guess fill)
$plain = @{ Scale = 1.25; Embolden = 0.5 }
$styles = [ordered]@{
  body_medium             = $plain
  body_medium_italic      = $plain
  body_medium_bold_italic = $plain
  body_small              = $plain
  speech                  = $plain
  indicator               = $plain
  quest                   = @{ Scale = 1.2; Outline = (C '202020'); OutlineWidth = 1; Shadow = (C '202020' 160); SDX = 1; SDY = 1 }
  world_text              = @{ Scale = 1.2; Outline = (C '101010'); OutlineWidth = 1; Shadow = (C '101010' 200); SDX = 2; SDY = 2 }
  header_large            = @{ Scale = 1.05; Outline = (C '101010'); OutlineWidth = 1.5; Shadow = (C '101010'); SDX = 3; SDY = 3 }
  header_drop             = @{ Scale = 1.05; Outline = (C '101010'); OutlineWidth = 1.5; Shadow = (C '101010'); SDX = 3; SDY = 3 }
  main_menu               = @{ Scale = 1.05; Outline = (C '201000'); OutlineWidth = 1.5; Shadow = (C '201000'); SDX = 2; SDY = 3 }
  header_credits          = @{ Scale = 1.05 }
  header_dark             = @{ Scale = 1.05 }
  header_special          = @{ Scale = 1.05; Fill = (C '002030'); Shadow = (C 'F0C080'); SDX = 4; SDY = 2 }
  header_glow             = @{ Scale = 1.05; Glow = (C '60F0D0' 70); GlowR = 3 }
  vectron_message         = @{ Scale = 1.0; Fill = (C 'B0E0F0'); Outline = (C '0080F0'); OutlineWidth = 2 }
}

$text = [IO.File]::ReadAllText($Charset)
# always include full-width punctuation used by the game UI
$text += '：（）、。！？「」『』～…＊／＋－％・ー'
$codes = [uint32[]]($text.ToCharArray() | Where-Object { [int]$_ -gt 0x7E } | ForEach-Object { [int]$_ } | Sort-Object -Unique)
if (-not $PngDir) { $PngDir = Join-Path $GameDir 'Bundle\Fonts' }
$family = "$FontFile|$FontFamily"
New-Item -ItemType Directory -Force $OutDir | Out-Null
$tmp = Join-Path $OutDir '_fnt_src'
New-Item -ItemType Directory -Force $tmp | Out-Null

$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $GameDir 'Bundle\data01.impak'))
try {
  foreach ($name in $styles.Keys) {
    $e = $zip.GetEntry("Fonts/$name.fnt")
    if (-not $e) { throw "Fonts/$name.fnt not found in data01.impak" }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $tmp "$name.fnt"), $true)
  }
} finally { $zip.Dispose() }

foreach ($name in $styles.Keys) {
  $s = $styles[$name]
  $f = [SwdJp.Bfnt]::Load((Join-Path $tmp "$name.fnt"))
  # do not replace glyphs the original font already has (Latin, punctuation)
  $todo = [uint32[]]($codes | Where-Object { -not $f.Find($_) })
  $png = [System.Drawing.Bitmap]::new((Join-Path $PngDir $f.Texture))
  $dark = $false
  $fill = if ($s.Fill) { $s.Fill } else { [SwdJp.Builder]::GuessFill($png, $f, 'HEOMNAabdeo', [ref]$dark) }
  $body = [SwdJp.Builder]::MeasureBody($png, $f, 72, $fill)   # 'H'
  $baseline = $body[1] + 1
  $em = ($body[1] - $body[0] + 1) * $s.Scale
  $st = [SwdJp.Style]::new()
  $st.Fill = $fill
  $st.Bold = $true
  if ($s.Embolden) { $st.Outline = $fill; $st.OutlineWidth = $s.Embolden }   # thicken thin strokes
  if ($s.Outline) { $st.Outline = $s.Outline; $st.OutlineWidth = $s.OutlineWidth }
  if ($s.Shadow) { $st.Shadow = $s.Shadow; $st.ShadowDX = $s.SDX; $st.ShadowDY = $s.SDY }
  if ($s.Glow) { $st.Glow = $s.Glow; $st.GlowRadius = $s.GlowR }
  $r = [SwdJp.Builder]::Render($family, [single]$em, $st, $todo)
  $outPng = Join-Path $OutDir $f.Texture
  [SwdJp.Builder]::Merge($f, $png, $r, [single]$baseline, 0, $outPng)
  $png.Dispose()
  foreach ($x in $r) { if ($x.Bmp) { $x.Bmp.Dispose() } }
  $f.Save((Join-Path $OutDir "$name.fnt"))
  $img = [System.Drawing.Image]::FromFile($outPng)
  "{0,-24} +{1} glyphs  em={2:0.0}px  -> {3}x{4}" -f $name, $todo.Count, $em, $img.Width, $img.Height
  $img.Dispose()
}
Remove-Item -Recurse -Force $tmp
