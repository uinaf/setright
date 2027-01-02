param([string]$Path, [string]$Sddl = 'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)')

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class DirProbe {
    [StructLayout(LayoutKind.Sequential)]
    public struct SECURITY_ATTRIBUTES {
        public int nLength;
        public IntPtr lpSecurityDescriptor;
        public bool bInheritHandle;
    }
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool ConvertStringSecurityDescriptorToSecurityDescriptorW(
        string StringSecurityDescriptor, uint StringSDRevision,
        out IntPtr SecurityDescriptor, out uint SecurityDescriptorSize);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool CreateDirectoryW(string lpPathName, ref SECURITY_ATTRIBUTES lpSecurityAttributes);
    [DllImport("kernel32.dll")]
    public static extern IntPtr LocalFree(IntPtr hMem);
    public static int CreateProtected(string path, string sddl) {
        IntPtr sd;
        uint size;
        if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(sddl, 1, out sd, out size)) {
            return 10000 + Marshal.GetLastWin32Error();
        }
        var sa = new SECURITY_ATTRIBUTES();
        sa.nLength = Marshal.SizeOf(typeof(SECURITY_ATTRIBUTES));
        sa.lpSecurityDescriptor = sd;
        sa.bInheritHandle = false;
        bool ok = CreateDirectoryW(path, ref sa);
        int err = Marshal.GetLastWin32Error();
        LocalFree(sd);
        return ok ? 0 : err;
    }
}
"@

$rc = [DirProbe]::CreateProtected($Path, $Sddl)
Write-Output "CREATE_DIRECTORY path=$Path sddl=$Sddl rc=$rc"
if ($rc -ne 0) {
    Write-Output ("WIN32_ERROR={0} {1}" -f $rc, (New-Object System.ComponentModel.Win32Exception($rc)).Message)
}
if (Test-Path -LiteralPath $Path) {
    $acl = Get-Acl -LiteralPath $Path
    $ownerSid = $acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value
    Write-Output "ACL owner=$($acl.Owner) owner_sid=$ownerSid protected=$($acl.AreAccessRulesProtected)"
    Write-Output "SDDL=$($acl.Sddl)"
    foreach ($r in $acl.Access) {
        $sid = $r.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value
        Write-Output ("ACE type={0} sid={1} rights={2} inherited={3} inher={4} prop={5}" -f $r.AccessControlType, $sid, $r.FileSystemRights, $r.IsInherited, $r.InheritanceFlags, $r.PropagationFlags)
    }
} else {
    Write-Output "ACL path_missing"
}
