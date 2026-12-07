# SteamWorld Dig 2 ".z" files: [u32 LE uncompressed size][zlib stream]
# Works on Windows PowerShell 5.1 and PowerShell 7 (no ZLibStream needed)
function Read-ZFile([string]$Path) {
  $b = [IO.File]::ReadAllBytes($Path)
  $size = [BitConverter]::ToUInt32($b, 0)
  $ms = [IO.MemoryStream]::new($b, 6, $b.Length - 6 - 4)   # skip size + 2-byte zlib header, drop adler32
  $ds = [IO.Compression.DeflateStream]::new($ms, [IO.Compression.CompressionMode]::Decompress)
  $o = New-Object IO.MemoryStream
  $ds.CopyTo($o); $ds.Dispose()
  $r = $o.ToArray()
  if ($r.Length -ne $size) { throw "size mismatch in $Path ($($r.Length) != $size)" }
  return ,$r
}

function Write-ZFile([string]$Path, [byte[]]$Data) {
  $a = [uint32]1; $c = [uint32]0
  foreach ($x in $Data) { $a = ($a + $x) % 65521; $c = ($c + $a) % 65521 }
  $adler = ($c -shl 16) -bor $a
  $o = New-Object IO.MemoryStream
  $o.Write([BitConverter]::GetBytes([uint32]$Data.Length), 0, 4)
  $o.WriteByte(0x78); $o.WriteByte(0xDA)
  $ds = [IO.Compression.DeflateStream]::new($o, [IO.Compression.CompressionLevel]::Optimal, $true)
  $ds.Write($Data, 0, $Data.Length); $ds.Dispose()
  $ab = [BitConverter]::GetBytes([uint32]$adler); [Array]::Reverse($ab)
  $o.Write($ab, 0, 4)
  [IO.File]::WriteAllBytes($Path, $o.ToArray())
}
