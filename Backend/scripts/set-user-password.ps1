$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$nodeExe = Join-Path $repositoryRoot 'DBMS_ToolsPackage\Server-Side\NodeJS\node.exe'

if (-not (Test-Path $nodeExe)) {
    $nodeCommand = Get-Command node.exe -ErrorAction SilentlyContinue
    if (-not $nodeCommand) {
        throw 'Node.js was not found. Install or configure Node.js before running this script.'
    }
    $nodeExe = $nodeCommand.Source
}

$staffId = Read-Host 'Existing Staff ID to reset'
$securePassword = Read-Host 'New password (minimum 12 characters)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)

try {
    $env:FNMS_STAFF_ID = $staffId
    $env:FNMS_NEW_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    & $nodeExe (Join-Path $PSScriptRoot 'set-user-password.js')
    if ($LASTEXITCODE -ne 0) {
        throw 'Password update failed. Review the message above.'
    }
}
finally {
    if ($bstr -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
    Remove-Item Env:FNMS_STAFF_ID -ErrorAction SilentlyContinue
    Remove-Item Env:FNMS_NEW_PASSWORD -ErrorAction SilentlyContinue
}
