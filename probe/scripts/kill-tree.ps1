$pidFile = $args[0]
$child = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList @('-NoProfile', '-NonInteractive', '-Command', 'Start-Sleep -Seconds 300') -PassThru -WindowStyle Hidden
Set-Content -Path $pidFile -Value ("{0} {1}" -f $PID, $child.Id) -Encoding ascii
Start-Sleep -Seconds 300
