# SteamWorld Dig 2 日本語化パッチ インストーラー / アンインストーラー
# Windows PowerShell 5.1 / PowerShell 7 対応
param(
  [string]$GameDir = '',
  [switch]$Uninstall,
  [switch]$Elevated,
  [switch]$NoPause
)
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptPath = $MyInvocation.MyCommand.Path
$PatchId = 'SWDig2-JP'
$FontNames = 'body_medium','body_medium_italic','body_medium_bold_italic','body_small','speech','indicator','quest','world_text',
             'header_large','header_drop','main_menu','header_credits','header_dark','header_special','header_glow','vectron_message'

# Steam版 5.1.1.1 のオリジナルの SHA256
#   impak:  = Bundle\data01.impak の中のファイル（読むだけで変更しない）
#   それ以外 = Bundle からの相対パス（バックアップしてから置き換える）
$ImpakHashes = [ordered]@{
  'Definitions/languages.xml'='8A20C962A23524C140085ED0EC9C6BA81D61801A05204AFE7C10A7D3260D1316'
  'Fonts/body_medium.fnt'='FD2BE090AA83DD89F9E49CFB56A1C48A4F664BC3936CEC5DD7A8CF5EE65610F6'
  'Fonts/body_medium_italic.fnt'='96089C438A296F07D3CE3F124B4ED255ED764D59D948F4DE4AA9E6CDF3905DDC'
  'Fonts/body_medium_bold_italic.fnt'='6E351DCC1989C1E867C817D1F09709C149713B495D966101958C37E60E70EF7C'
  'Fonts/body_small.fnt'='1DE0C208D60FA7FDACE68E0E14BC9488986C83ADCB8C66C93C134B01E64AB29B'
  'Fonts/speech.fnt'='5596D45321E6A96CB868EB55337267E15A8639609690228B0475E2D2F70DA871'
  'Fonts/indicator.fnt'='4EE51674869477ABBFA13D68520FE66C4CD980C19B4E5472406E0235EDCAC3F4'
  'Fonts/quest.fnt'='B37DC94A047269B9286DBB1EB6322ADA2BE8B02FF8C6CFDF14D400A8957B76A6'
  'Fonts/world_text.fnt'='B50E7749463D494554484DD638115A4D39EDE4A69A041E0A89DCCDCA87C66E0D'
  'Fonts/header_large.fnt'='6BA2FEFC4A39CF25439898ED8B6150664AB73D825B3A1240C39D37E05C69F869'
  'Fonts/header_drop.fnt'='5C2DE6A78BAE1ADD5D9A7AEE592108EA11532234AFE65B6575B56D51A2BE3B8E'
  'Fonts/main_menu.fnt'='70C6D45B043FF2C0AD7C24B49C1DE16E2CDCE156E0A8ED2B82C73662751E77E5'
  'Fonts/header_credits.fnt'='7A0903A0303B2B48B487B982A1FECA6570F483C9D0F50023B2D33D1036542CF8'
  'Fonts/header_dark.fnt'='0A73EA82204B77B256941ED65600562E90D4F9B6DCB64F0893C72DFABAA881D1'
  'Fonts/header_special.fnt'='13F835C1871E53A21FB496486428D41592B6D7C4A99DB99CAEF05E516A73BF13'
  'Fonts/header_glow.fnt'='8DFC5919E3E9546FFCCE8D869E9543DFD25E98D50E581B2EA3A08C0EA052AE4A'
  'Fonts/vectron_message.fnt'='FA63BF0595638F44B572A02FF1E63CB86F54025A67DAFEB6A142E7185149C302'
}
$Replaced = [ordered]@{
  'Language\ja.csv.z'='E6EBA7FC185521A34082103FF2405FBE568FA65DE91DFE56BC95E76F21BD320E'
  'Fonts\body_medium.png'='9C222D64A1FC81DD93BE397DFE5F99AC63E2DF865CD49F2B2433771472707F6F'
  'Fonts\body_medium_italic.png'='463E8217D196D08074940A0980D7F4DB3A11F420767047557BE34ECB4A18E1D8'
  'Fonts\body_medium_bold_italic.png'='463E8217D196D08074940A0980D7F4DB3A11F420767047557BE34ECB4A18E1D8'
  'Fonts\body_small.png'='47226C4BD2542AD80FCAD6BF4BBDBCC5FE700A2E0A010B50DC134AB2782C5FDD'
  'Fonts\speech.png'='2012653662C7286067AAFA33F1C1483EB0437D8F4B4EE90531A1E5B20E2CFE8B'
  'Fonts\indicator.png'='29ED4F1A08E6897FA66E3611C9A3B856E87AC02DF00407CEFD11C1D68A89B660'
  'Fonts\quest.png'='EE8CB1029F3DE2AAD5053B0AF295A5884181DDAED53D78A7C2E253DBBDD200A9'
  'Fonts\world_text.png'='46C0CFEA1597832C0CBE2B9FFF132C77E0EFE2B6E1719FD5C93EE24927B86C6E'
  'Fonts\header_large.png'='687564EC7C38D36E585A2C7ADCC87172A5FE30BE1B8E9D59AF351FC69DF0494D'
  'Fonts\header_drop.png'='13B0CF60520A407CC4449CED657EABDA7F35DFE678F0A5960C384ED492CDE17F'
  'Fonts\main_menu.png'='BB820F26FAD74BFD1B290B9CE2F4B4438DA63DB8304FF1F019FDA5CFA6C0EBA6'
  'Fonts\header_credits.png'='C639A6569CA34842FE32840A6FA593C401502639E995AD8AB668C749D531968B'
  'Fonts\header_dark.png'='52A8A2AF878E07C60DB3913BB82593CE2291AD314867C9119F34DB04E9B9AEBD'
  'Fonts\header_special.png'='30D2E2A56AB44135B30DC363F985FFBC80B44329554E0D3C51E3AE57CD2E41E9'
  'Fonts\header_glow.png'='80D32F9895B3B4B74D938740C0322DB6AA6A14681A931BF53AEA8E3338812C67'
  'Fonts\vectron_message.png'='46CDFA2CC6418BBA386D2F59F6628F6D98647CD4B6EFBBD44E6C2B00556316C9'
}
# 新しく追加するファイル（ゲームに元々無いもの。アンインストールで削除する）
$Added = @('Definitions\languages.xml', 'Language\ja_conversations.csv') + ($FontNames | ForEach-Object { "Fonts\$_.fnt" })

function Write-Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }

function Find-GameDir {
  $cands = New-Object System.Collections.Generic.List[string]
  foreach ($k in 'HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam') {
    try { $p = (Get-ItemProperty $k -ErrorAction Stop); foreach ($v in 'SteamPath','InstallPath') { if ($p.$v) { $cands.Add(($p.$v -replace '/','\')) } } } catch {}
  }
  $cands.Add("${env:ProgramFiles(x86)}\Steam")
  $libs = New-Object System.Collections.Generic.List[string]
  foreach ($s in $cands | Select-Object -Unique) {
    $libs.Add($s)
    $vdf = Join-Path $s 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) { foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { $libs.Add(($m.Groups[1].Value -replace '\\\\','\')) } }
  }
  foreach ($l in $libs | Select-Object -Unique) {
    $d = Join-Path $l 'steamapps\common\SteamWorld Dig 2'
    if (Test-Path -LiteralPath (Join-Path $d 'Dig2.exe')) { return $d }
  }
  return $null
}

# Documents\My Games\SteamWorld Dig 2\<数字>\settings.xml（Steam アカウントごと）
function Get-SettingsFiles {
  $root = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\SteamWorld Dig 2'
  if (-not (Test-Path -LiteralPath $root)) { return @() }
  return @(Get-ChildItem -LiteralPath $root -Directory | ForEach-Object { Join-Path $_.FullName 'settings.xml' } | Where-Object { Test-Path -LiteralPath $_ })
}

function Set-LanguageSetting([string]$path, [string]$value) {
  $c = [IO.File]::ReadAllText($path)
  if ($c -match 'Key="Language.Custom"') { $c = [regex]::Replace($c, 'Key="Language.Custom" Value="[^"]*"', "Key=`"Language.Custom`" Value=`"$value`"") }
  elseif ($c -match '</Settings>') { $c = $c.Replace('</Settings>', "`t<Setting Key=`"Language.Custom`" Value=`"$value`" />`r`n</Settings>") }
  else { return }
  [IO.File]::WriteAllText($path, $c, (New-Object Text.UTF8Encoding $false))
}

function Copy-Literal($from, $to) {
  New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
  [IO.File]::Copy($from, $to, $true)
}

function Get-Sha256([byte[]]$bytes) {
  $sha = [Security.Cryptography.SHA256]::Create()
  try { return ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-','') } finally { $sha.Dispose() }
}

function Read-ImpakEntry($zip, [string]$name) {
  $e = $zip.GetEntry($name)
  if (-not $e) { throw "data01.impak に $name がありません（ゲームのバージョン違い）。" }
  $s = $e.Open(); $m = New-Object IO.MemoryStream
  try { $s.CopyTo($m) } finally { $s.Dispose() }
  return ,$m.ToArray()
}

$exitCode = 0
try {
  if (-not $GameDir) { $GameDir = Find-GameDir }
  if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir 'Dig2.exe'))) {
    throw "SteamWorld Dig 2 のインストール先が見つかりません。install.bat にゲームフォルダ（Dig2.exe のあるフォルダ）をドラッグ＆ドロップしてください。"
  }
  $GameDir = (Resolve-Path -LiteralPath $GameDir).Path
  $Bundle = Join-Path $GameDir 'Bundle'
  $Backup = Join-Path $GameDir "$PatchId-backup"
  Write-Host "ゲームフォルダ: $GameDir"

  # 書き込み権限が無ければ管理者として再実行
  $probe = Join-Path $Bundle "$PatchId-write-test.tmp"
  try { [IO.File]::WriteAllText($probe, 'x'); [IO.File]::Delete($probe) }
  catch {
    Write-Host 'ゲームフォルダに書き込めないため、管理者として再実行します。'
    if ($Elevated) { throw '管理者として実行しても、ゲームフォルダに書き込めませんでした。' }
    $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$ScriptPath`"",'-GameDir',"`"$GameDir`"",'-Elevated')
    if ($Uninstall) { $argList += '-Uninstall' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $argList -Wait
    return
  }

  if ($Uninstall) {
    Write-Step 'アンインストール（元のファイルを復元）'
    if (-not (Test-Path -LiteralPath $Backup)) {
      throw 'バックアップが見つかりません（インストールされていないようです）。Steam の「ゲームファイルの整合性を確認」でも元に戻せます。'
    }
    foreach ($rel in $Replaced.Keys) {
      $b = Join-Path $Backup $rel
      if (Test-Path -LiteralPath $b) { Copy-Literal $b (Join-Path $Bundle $rel) }
    }
    foreach ($rel in $Added) {
      $p = Join-Path $Bundle $rel
      if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }
    $defs = Join-Path $Bundle 'Definitions'
    if ((Test-Path -LiteralPath $defs) -and -not (Get-ChildItem -LiteralPath $defs -Force)) { Remove-Item -LiteralPath $defs -Force }
    # 言語設定を、インストール前の値に戻す
    $sb = Join-Path $Backup 'settings'
    if (Test-Path -LiteralPath $sb) {
      foreach ($s in Get-SettingsFiles) {
        $b = Join-Path $sb ((Split-Path (Split-Path $s) -Leaf) + '.xml')
        if (Test-Path -LiteralPath $b) {
          $m = [regex]::Match([IO.File]::ReadAllText($b), 'Key="Language.Custom" Value="([^"]*)"')
          Set-LanguageSetting $s $(if ($m.Success) { $m.Groups[1].Value } else { '' })
        }
      }
    }
    Remove-Item -LiteralPath $Backup -Recurse -Force
    Write-Host "`n元に戻しました。" -ForegroundColor Green
    return
  }

  Write-Step '元のファイルを確認'
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $Bundle 'data01.impak'))
  try {
    foreach ($name in $ImpakHashes.Keys) {
      if ((Get-Sha256 (Read-ImpakEntry $zip $name)) -ne $ImpakHashes[$name]) {
        throw "data01.impak の $name が想定と違います（ゲームのバージョン違い）。"
      }
    }
    $langXml = Read-ImpakEntry $zip 'Definitions/languages.xml'
  } finally { $zip.Dispose() }
  foreach ($rel in $Replaced.Keys) {
    $b = Join-Path $Backup $rel
    $src = if (Test-Path -LiteralPath $b) { $b } else { Join-Path $Bundle $rel }
    if (-not (Test-Path -LiteralPath $src)) { throw "$rel がありません。Steam の「ゲームファイルの整合性を確認」をしてから再実行してください。" }
    if ((Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne $Replaced[$rel]) {
      throw "$rel が想定と違います（ゲームのバージョン違いか、別の改造が適用済み）。Steam の「ゲームファイルの整合性を確認」をしてから再実行してください。"
    }
  }
  if (-not (Test-Path -LiteralPath $Backup)) {
    foreach ($rel in $Added) {
      if (Test-Path -LiteralPath (Join-Path $Bundle $rel)) { throw "Bundle\$rel が既にあります（別の改造が適用済み？）。取り除いてから再実行してください。" }
    }
  }

  Write-Step 'バックアップを作成'
  foreach ($rel in $Replaced.Keys) {
    $b = Join-Path $Backup $rel
    if (-not (Test-Path -LiteralPath $b)) { Copy-Literal (Join-Path $Bundle $rel) $b }
  }
  $sb = Join-Path $Backup 'settings'
  foreach ($s in Get-SettingsFiles) {
    $b = Join-Path $sb ((Split-Path (Split-Path $s) -Leaf) + '.xml')
    if (-not (Test-Path -LiteralPath $b)) { Copy-Literal $s $b }
  }

  Write-Step '日本語フォントを生成（少し時間がかかります）'
  $tmp = Join-Path ([IO.Path]::GetTempPath()) "$PatchId-fonts"
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
  # 元の画像はバックアップから読む（何度実行しても同じ結果になる）
  & (Join-Path $Here 'tools\build_fonts.ps1') -GameDir $GameDir -PngDir (Join-Path $Backup 'Fonts') -OutDir $tmp `
      -Charset (Join-Path $Here 'data\charset.txt') -FontFile (Join-Path $Here 'font\BIZUDPGothic-Bold.ttf') | Out-Null

  Write-Step '言語リストに日本語を追加'
  $enc = New-Object Text.UTF8Encoding $false
  $xml = $enc.GetString($langXml).TrimStart([char]0xFEFF)
  if ($xml -notmatch '<File>ja</File>') {
    $block = "`t<Language>`n`t`t<File>ja</File>`n`t`t<LocalizedNameId>language_japanese</LocalizedNameId>`n`t`t<LocalizedDescriptionId>menu_options_category_language_desc</LocalizedDescriptionId>`n`t</Language>`n"
    $i = $xml.LastIndexOf('</LanguageDefinitions>')
    if ($i -lt 0) { throw 'languages.xml の形式が想定と違います。' }
    $xml = $xml.Insert($i, $block)
  }
  $langOut = Join-Path $tmp 'languages.xml'
  [IO.File]::WriteAllText($langOut, $xml, $enc)

  Write-Step '日本語テキストを圧縮'
  . (Join-Path $Here 'tools\ZFile.ps1')
  $jaZ = Join-Path $tmp 'ja.csv.z'
  Write-ZFile $jaZ ([IO.File]::ReadAllBytes((Join-Path $Here 'data\ja.csv')))

  Write-Step 'ファイルを適用'
  foreach ($n in $FontNames) {
    Copy-Literal (Join-Path $tmp "$n.fnt") (Join-Path $Bundle "Fonts\$n.fnt")
    Copy-Literal (Join-Path $tmp "$n.png") (Join-Path $Bundle "Fonts\$n.png")
  }
  Copy-Literal $langOut (Join-Path $Bundle 'Definitions\languages.xml')
  Copy-Literal $jaZ (Join-Path $Bundle 'Language\ja.csv.z')
  Copy-Literal (Join-Path $Here 'data\ja_conversations.csv') (Join-Path $Bundle 'Language\ja_conversations.csv')
  Remove-Item -LiteralPath $tmp -Recurse -Force
  foreach ($s in Get-SettingsFiles) { Set-LanguageSetting $s 'ja' }

  Write-Host "`n日本語化が完了しました。ゲームを起動してください。" -ForegroundColor Green
  Write-Host '（日本語にならないときは、オプション → 言語 で「日本語」を選んでください）'
}
catch {
  Write-Host "`nエラー: $($_.Exception.Message)" -ForegroundColor Red
  $exitCode = 1
}
finally {
  # 管理者として開いた別ウィンドウは、結果を読めるように止めておく
  if ($Elevated -and -not $NoPause) { Read-Host 'Enter キーで閉じます' | Out-Null }
}
exit $exitCode
