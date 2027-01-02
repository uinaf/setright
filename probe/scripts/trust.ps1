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
$deleteMask = [int64]0x10000 -bor [int64]0x40000 -bor [int64]0x80000

foreach ($p in $paths) {
    Write-Output "=== TRUST $p"
    $acl = Get-Acl -LiteralPath $p
    $ownerSid = $acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value
    $ownerTrusted = $trustedOwners -contains $ownerSid
    Write-Output "OWNER=$($acl.Owner) OWNER_SID=$ownerSid OWNER_TRUSTED=$ownerTrusted PROTECTED=$($acl.AreAccessRulesProtected)"
    Write-Output "SDDL=$($acl.Sddl)"
    $directBad = $false
    $anyBad = $false
    $parentBad = $false
    $parentSelfBad = $false
    foreach ($r in $acl.Access) {
        try {
            $sid = $r.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value
        } catch {
            $sid = $r.IdentityReference.Value
        }
        $trustedSid = $trustedOwners -contains $sid
        $mask = [int64]([uint32]([int]$r.FileSystemRights))
        $inherits = ($r.InheritanceFlags -ne [System.Security.AccessControl.InheritanceFlags]::None)
        $inheritOnly = (($r.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0)
        $allow = ($r.AccessControlType -eq [System.Security.AccessControl.AccessControlType]::Allow)
        $untrustedAllow = $allow -and (-not $trustedSid)
        $dangerDirect = $untrustedAllow -and (-not $inheritOnly) -and (($mask -band $writeMask) -ne 0)
        $dangerAny = $untrustedAllow -and (($mask -band $writeMask) -ne 0)
        $dangerParent = $untrustedAllow -and (($mask -band [int64]0x40) -ne 0 -or ($inherits -and (($mask -band $deleteMask) -ne 0)))
        $dangerParentSelf = $untrustedAllow -and (-not $inheritOnly) -and (($mask -band ([int64]0x40 -bor $deleteMask)) -ne 0)
        if ($dangerDirect) { $directBad = $true }
        if ($dangerAny) { $anyBad = $true }
        if ($dangerParent) { $parentBad = $true }
        if ($dangerParentSelf) { $parentSelfBad = $true }
        Write-Output ("ACE type={0} sid={1} trusted={2} mask=0x{3:x} inherited={4} inher={5} prop={6} apply_self={7} danger_direct={8} danger_any={9} danger_parent={10} danger_parent_self={11}" -f $r.AccessControlType, $sid, $trustedSid, $mask, $r.IsInherited, $r.InheritanceFlags, $r.PropagationFlags, (-not $inheritOnly), $dangerDirect, $dangerAny, $dangerParent, $dangerParentSelf)
    }
    Write-Output "RULE owner_trusted=$ownerTrusted target_direct_refused=$(-not $ownerTrusted -or $directBad) target_any_refused=$(-not $ownerTrusted -or $anyBad) parent_refused=$(-not $ownerTrusted -or $parentBad) parent_self_refused=$(-not $ownerTrusted -or $parentSelfBad)"
}
