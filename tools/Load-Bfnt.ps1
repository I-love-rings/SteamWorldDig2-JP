# Compiles Bfnt.cs into the current PowerShell session (Windows PowerShell 5.1 and PowerShell 7)
if (-not ('SwdJp.Bfnt' -as [type])) {
    $src = Join-Path $PSScriptRoot 'Bfnt.cs'
    if ($PSVersionTable.PSEdition -ne 'Core') {
        Add-Type -AssemblyName System.Drawing
        Add-Type -Path $src -ReferencedAssemblies System.Drawing -ErrorAction Stop
    } else {
        Add-Type -AssemblyName System.Drawing
        $null = [System.Drawing.Bitmap]::new(1,1)
        $extra = [AppDomain]::CurrentDomain.GetAssemblies() |
            Where-Object { -not $_.IsDynamic -and $_.Location -and $_.GetName().Name -match '^System\.(Drawing\.Common|Private\.Windows\..*)$' } |
            ForEach-Object Location | Sort-Object -Unique
        $refs = @('System.Drawing.Primitives','System.Collections','System.Linq','System.ComponentModel.Primitives') + $extra
        Add-Type -Path $src -ReferencedAssemblies $refs -ErrorAction Stop
    }
}
