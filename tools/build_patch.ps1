# Assemble the distributable patch folder + zip, and check that no game file is included.
param([string]$Version = '0.1.0',
      [string]$GameDir = 'C:\Program Files (x86)\Steam\steamapps\common\SteamWorld Dig 2')
$ErrorActionPreference = 'Stop'
$W = Split-Path $PSScriptRoot
$name = "SWDig2-JP-$Version"
$dist = Join-Path $W "patch\dist\$name"
if (Test-Path -LiteralPath $dist) { [IO.Directory]::Delete($dist, $true) }
New-Item -ItemType Directory -Force "$dist\tools", "$dist\data", "$dist\font" | Out-Null

$bom = New-Object Text.UTF8Encoding $true
$nobom = New-Object Text.UTF8Encoding $false
function Copy-Text($from, $to, $enc, [switch]$Crlf) {
  $t = [IO.File]::ReadAllText($from).TrimStart([char]0xFEFF)
  if ($Crlf) { $t = ($t -replace "`r`n", "`n") -replace "`n", "`r`n" }
  [IO.File]::WriteAllText($to, $t, $enc)
}

# scripts: UTF-8 with BOM so Windows PowerShell 5.1 reads the Japanese text correctly
Copy-Text "$W\patch\install.ps1" "$dist\install.ps1" $bom -Crlf
foreach ($f in 'build_fonts.ps1', 'Load-Bfnt.ps1', 'ZFile.ps1') { Copy-Text "$W\tools\$f" "$dist\tools\$f" $bom -Crlf }
Copy-Text "$W\tools\Bfnt.cs" "$dist\tools\Bfnt.cs" $bom -Crlf
[IO.File]::WriteAllText("$dist\install.bat", "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"%~dp0install.ps1`" -GameDir `"%~1`"`r`npause`r`n", [Text.Encoding]::ASCII)
[IO.File]::WriteAllText("$dist\uninstall.bat", "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"%~dp0install.ps1`" -GameDir `"%~1`" -Uninstall`r`npause`r`n", [Text.Encoding]::ASCII)
# README (Japanese, CRLF, BOM for Notepad) + full OFL text
$readme = [IO.File]::ReadAllText("$W\patch\README_head.txt") + [IO.File]::ReadAllText("$W\patch\font\OFL.txt")
$readme = ($readme -replace "`r`n", "`n") -replace "`n", "`r`n"
[IO.File]::WriteAllText("$dist\README.txt", $readme, $bom)
Copy-Item "$W\patch\font\BIZUDPGothic-Bold.ttf", "$W\patch\font\OFL.txt" "$dist\font\"
# translation data (game reads them as UTF-8; keep the bytes as built)
Copy-Item "$W\build\ja.csv", "$W\build\ja_conversations.csv", "$W\build\charset.txt" "$dist\data\"

# --- check: no file of the patch is identical to a game file (loose or inside data01.impak)
$game = @{}
Get-ChildItem -LiteralPath $GameDir -Recurse -File | ForEach-Object { $game[(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash] = $_.FullName }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$sha = [Security.Cryptography.SHA256]::Create()
$zip = [IO.Compression.ZipFile]::OpenRead("$GameDir\Bundle\data01.impak")
foreach ($e in $zip.Entries) {
  if ($e.Length -eq 0) { continue }
  $s = $e.Open(); $m = New-Object IO.MemoryStream; $s.CopyTo($m); $s.Dispose()
  $game[([BitConverter]::ToString($sha.ComputeHash($m.ToArray())) -replace '-', '')] = "impak:$($e.FullName)"
}
$zip.Dispose()
$bad = 0
foreach ($f in Get-ChildItem -LiteralPath $dist -Recurse -File) {
  $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
  if ($game.ContainsKey($h)) { Write-Warning "$($f.Name) is identical to game file $($game[$h])"; $bad++ }
  if ($f.Extension -in '.png', '.fnt', '.z', '.impak', '.xml', '.exe', '.dll') { Write-Warning "unexpected file type: $($f.FullName)"; $bad++ }
}
if ($bad) { throw "$bad problem(s) found" }

$zipPath = Join-Path $W "patch\dist\$name.zip"
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath }
[IO.Compression.ZipFile]::CreateFromDirectory($dist, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $true)
Get-ChildItem -LiteralPath $dist -Recurse -File | ForEach-Object { '{0,10:N0}  {1}' -f $_.Length, $_.FullName.Substring($dist.Length + 1) }
"zip: $zipPath ($('{0:N0}' -f (Get-Item $zipPath).Length) bytes)"
