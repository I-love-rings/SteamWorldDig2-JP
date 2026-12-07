# Merge translation TSVs, validate them against the English source, and write the game CSVs.
#   translation\ja_*.tsv   -> build\ja.csv               (from en.csv)
#   translation\conv_*.tsv -> build\ja_conversations.csv (from en_conversations.csv)
#   translation\keep_en.txt: keys that stay in English on purpose (machine code etc.)
param([string]$SrcDir = "D:\SteamWorld Dig 2日本語化\analysis",
      [string]$OutDir = "D:\SteamWorld Dig 2日本語化\build")
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$utf8 = New-Object Text.UTF8Encoding $false
$keep = @{}
$kf = Join-Path $root 'translation\keep_en.txt'
if (Test-Path $kf) { foreach ($k in [IO.File]::ReadAllLines($kf)) { if ($k.Trim()) { $keep[$k.Trim()] = 1 } } }

function Read-Tsv([string]$pattern) {
  $ja = [ordered]@{}
  foreach ($f in Get-ChildItem (Join-Path $root 'translation') -Filter $pattern | Sort-Object Name) {
    $n = 0
    foreach ($l in [IO.File]::ReadAllLines($f.FullName)) {
      $n++
      if (-not $l.Trim() -or $l.StartsWith('#')) { continue }
      $p = $l.Split("`t")
      if ($p.Count -ne 2) { throw "$($f.Name):$n bad column count" }
      if ($ja.Contains($p[0])) { Write-Warning "duplicate key $($p[0]) in $($f.Name)" }
      $ja[$p[0]] = $p[1]
    }
  }
  return $ja
}

# English CSV field 2 (unquote CSV-style "...""...")
function Get-Field([string]$s) {
  if ($s.Length -ge 2 -and $s.StartsWith('"') -and $s.EndsWith('"')) { return $s.Substring(1, $s.Length - 2).Replace('""', '"') }
  return $s
}

function Get-Tokens([string]$s) {
  (([regex]::Matches($s, '\{[^}]*\}|%\d+%|%%|\\n') | ForEach-Object Value | Sort-Object) -join ' ')
}

$script:errors = 0
$script:allText = New-Object Text.StringBuilder
function Build([string]$srcName, [string]$pattern, [string]$outName) {
  $ja = Read-Tsv $pattern
  $lines = [IO.File]::ReadAllLines((Join-Path $SrcDir $srcName))
  $seen = @{}
  $out = New-Object Collections.Generic.List[string]
  $first = $true
  foreach ($l in $lines) {
    if ($first) { $out.Add($l); $first = $false; continue }   # header row
    if ($l.StartsWith('#') -or -not $l.Contains("`t")) { $out.Add($l); continue }
    $p = $l.Split("`t")
    $k = $p[0]; $en = Get-Field $p[1]
    $seen[$k] = 1
    if ($keep.Contains($k)) { $out.Add("$k`t$($p[1])`t"); continue }
    if (-not $ja.Contains($k)) { Write-Warning "missing: $k"; $script:errors++; $out.Add("$k`t$($p[1])`t"); continue }
    $t = $ja[$k]
    if ((Get-Tokens $en) -ne (Get-Tokens $t)) { Write-Warning "token mismatch $k : en[$(Get-Tokens $en)] ja[$(Get-Tokens $t)]"; $script:errors++ }
    if ($t.Contains('"')) { Write-Warning "double quote in $k"; $script:errors++ }
    if (-not $t.Trim()) { Write-Warning "empty: $k"; $script:errors++ }
    [void]$script:allText.Append($t)
    $out.Add("$k`t$t`t")
  }
  foreach ($k in $ja.Keys) { if (-not $seen.Contains($k)) { Write-Warning "unknown key: $k"; $script:errors++ } }
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  [IO.File]::WriteAllText((Join-Path $OutDir $outName), (($out -join "`n") + "`n"), $utf8)
  "$outName : source rows=$($seen.Count) translated=$($ja.Count)"
}

Build 'en.csv' 'ja_*.tsv' 'ja.csv'
Build 'en_conversations.csv' 'conv_*.tsv' 'ja_conversations.csv'
$chars = ($script:allText.ToString().ToCharArray() | Where-Object { [int]$_ -gt 0x7E } | Sort-Object -Unique { [int]$_ })
[IO.File]::WriteAllText((Join-Path $OutDir 'charset.txt'), (-join $chars), $utf8)
"errors=$($script:errors) unique non-ASCII chars=$($chars.Count)"
if ($script:errors) { exit 1 }
