$i = 0
foreach ($a in $args) {
    $bytes = [Text.Encoding]::UTF8.GetBytes([string]$a)
    $hex = ($bytes | ForEach-Object { $_.ToString('x2') }) -join ''
    Write-Output ("ARG{0} len={1} hex={2}" -f $i, ([string]$a).Length, $hex)
    $i++
}
Write-Output ("ARGC={0}" -f $args.Count)
