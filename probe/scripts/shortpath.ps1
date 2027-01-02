Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class PathProbe {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern uint GetLongPathNameW(string shortPath, StringBuilder longPath, uint size);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern uint GetShortPathNameW(string longPath, StringBuilder shortPath, uint size);
}
"@

$short = 'C:\PROGRA~1'
$sb = New-Object System.Text.StringBuilder 1024
$n = [PathProbe]::GetLongPathNameW($short, $sb, [uint32]$sb.Capacity)
Write-Output "GETLONGPATH $short -> $($sb.ToString()) len=$n err=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())"
$long = 'C:\Program Files'
$sb2 = New-Object System.Text.StringBuilder 1024
$n2 = [PathProbe]::GetShortPathNameW($long, $sb2, [uint32]$sb2.Capacity)
Write-Output "GETSHORTPATH $long -> $($sb2.ToString()) len=$n2 err=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())"
