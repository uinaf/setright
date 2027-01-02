chcp 65001 | Out-Null
Write-Output ("cp=" + [Console]::OutputEncoding.CodePage)
$text = "caf" + [char]0x00E9 + "-" + [char]0x20AC + "-" + [char]0x6F22 + "-" + [char]::ConvertFromUtf32(0x1F600)
Write-Output $text
