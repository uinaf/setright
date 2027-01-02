$trustedOwners = @(
    'S-1-5-18',
    'S-1-5-32-544',
    'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
)
$paths = @(
    'C:\',
    'C:\Windows',
    'C:\Windows\System32',
    'C:\Windows\System32\WindowsPowerShell\v1.0',
    'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
    'C:\Program Files',
    'C:\ProgramData'
)
$writeMask = [int64]0x10000000 -bor [int64]0x40000000 -bor [int64]0x2 -bor [int64]0x4 -bor [int64]0x10 -bor [int64]0x100 -bor [int64]0x10000 -bor [int64]0x40000 -bor [int64]0x80000
$contentMask = [int64]0x40 -bor [int64]0x10000 -bor [int64]0x40000 -bor [int64]0x80000

foreach ($p in $paths) {
    Write-Output "=== TRUST $p"
    $acl = Get-Acl -LiteralPath $p
    $ownerSid = $acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value
    $ownerTrusted = $trustedOwners -contains $ownerSid
    Write-Output "OWNER=$($acl.Owner) OWNER_SID=$ownerSid OWNER_TRUSTED=$ownerTrusted PROTECTED=$($acl.AreAccessRulesProtected)"
    Write-Output "SDDL=$($acl.Sddl)"
    $objectBad = $false
    $contentBad = $false
    foreach ($r in $acl.Access) {
        $sid = $r.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value
        $trustedSid = $trustedOwners -contains $sid
        $mask = [int64]$r.FileSystemRights
        $inherits = $r.InheritanceFlags -ne [System.Security.AccessControl.InheritanceFlags]::None
        $allow = $r.AccessControlType -eq [System.Security.AccessControl.AccessControlType]::Allow
        $untrustedAllow = $allow -and (-not $trustedSid)
        $dangerObject = $untrustedAllow -and (($mask -band $writeMask) -ne 0)
        $dangerContents = $untrustedAllow -and (($mask -band [int64]0x40) -ne 0 -or ($inherits -and (($mask -band $contentMask) -ne 0)))
        if ($dangerObject) { $objectBad = $true }
        if ($dangerContents) { $contentBad = $true }
        Write-Output ("ACE type={0} sid={1} trusted={2} rights={3} mask=0x{4:x} inherited={5} inher={6} prop={7} danger_object={8} danger_contents={9}" -f $r.AccessControlType, $sid, $trustedSid, $r.FileSystemRights, $mask, $r.IsInherited, $r.InheritanceFlags, $r.PropagationFlags, $dangerObject, $dangerContents)
    }
    Write-Output "RULE owner_trusted=$ownerTrusted refuse_as_target=$(-not $ownerTrusted -or $objectBad) refuse_as_parent=$(-not $ownerTrusted -or $contentBad)"
}
