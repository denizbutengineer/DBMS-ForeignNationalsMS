#requires -Version 5.1
<#
.SYNOPSIS
  Restore the existing frontend/backend npm dependencies using portable Node.js.
.DESCRIPTION
  Reads Backend/package-lock.json and Frontend/package-lock.json from the
  repository. Runs npm ci for each existing project; it NEVER scaffolds React
  or Express and NEVER creates/replaces a package-lock.json.
  Uses only DBMS_ToolsPackage/Server-Side/NodeJS, not a system installation.
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Project.ps1
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Project.ps1 -Only Frontend
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Project.ps1 -Check
#>
[CmdletBinding()]
param(
    [ValidateSet('All', 'Backend', 'Frontend')]
    [string]$Only = 'All',
    [string]$PackageRoot,
    [switch]$Check
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-OK([string]$Message) { Write-Host "[ OK ] $Message" -ForegroundColor Green }
function Write-WarningText([string]$Message) { Write-Host "[WARN] $Message" -ForegroundColor Yellow }
function Write-Failure([string]$Message) { Write-Host "[FAIL] $Message" -ForegroundColor Red }

try {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or
        -not [Environment]::Is64BitOperatingSystem) {
        throw 'Setup-Project.ps1 supports Windows x64 only.'
    }

    $repoRoot = Split-Path -Parent $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($PackageRoot)) {
        $PackageRoot = Join-Path $repoRoot 'DBMS_ToolsPackage'
    }
    $PackageRoot = [IO.Path]::GetFullPath($PackageRoot)
    $nodeDirectory = Join-Path $PackageRoot 'Server-Side\NodeJS'
    $nodeExe = Join-Path $nodeDirectory 'node.exe'
    $npmCmd = Join-Path $nodeDirectory 'npm.cmd'

    if (-not (Test-Path -LiteralPath $nodeExe -PathType Leaf) -or
        -not (Test-Path -LiteralPath $npmCmd -PathType Leaf)) {
        throw "Portable Node.js/npm is missing at $nodeDirectory. Run Tools\Setup-Tools.ps1 first."
    }

    $targets = if ($Only -eq 'All') { @('Backend', 'Frontend') } else { @($Only) }
    $projectCount = 0
    $validTargets = New-Object System.Collections.Generic.List[string]

    foreach ($name in $targets) {
        $folder = Join-Path $repoRoot $name
        $manifest = Join-Path $folder 'package.json'
        $lockfile = Join-Path $folder 'package-lock.json'

        if (-not (Test-Path -LiteralPath $folder -PathType Container) -or
            -not (Test-Path -LiteralPath $manifest -PathType Leaf)) {
            if ($Only -ne 'All') {
                throw "$name/package.json does not exist. Create the project first, then retry."
            }
            Write-Info "$name has no package.json yet; skipped (project not created)."
            continue
        }

        $projectCount++
        if (-not (Test-Path -LiteralPath $lockfile -PathType Leaf)) {
            throw "$name/package-lock.json is missing. On the initial developer machine run npm install inside $name, commit the resulting lockfile, and then use Setup-Project.ps1 on other machines."
        }

        $validTargets.Add($name)
        Write-OK "$name has package.json + package-lock.json"
    }

    if ($projectCount -eq 0) {
        throw 'No Backend/Frontend npm project exists yet. This setup restores existing projects; it does not scaffold React or Express.'
    }

    if ($Check) {
        Write-OK "Portable Node.js found at $nodeExe"
        Write-Info 'Check mode: no packages were downloaded or changed.'
        exit 0
    }

    # Scope PATH and npm cache to this one process and its children.
    # The caller's machine/user PATH is never modified permanently.
    $oldPath = $env:PATH
    $oldCache = $env:npm_config_cache
    $oldNotifier = $env:npm_config_update_notifier
    try {
        $env:PATH = "$nodeDirectory;$oldPath"
        $env:npm_config_cache = Join-Path $PackageRoot 'Cache\npm'
        $env:npm_config_update_notifier = 'false'
        foreach ($name in $validTargets) {
            $folder = Join-Path $repoRoot $name
            Write-Info "Installing locked dependencies for $name with portable npm ci ..."
            Push-Location -LiteralPath $folder
            try {
                # PowerShell 5.1 can treat warnings on native stderr as errors.
                # Use the process exit code to determine npm success/failure.
                $previousPreference = $ErrorActionPreference
                $ErrorActionPreference = 'Continue'
                try {
                    & $npmCmd ci --no-audit --no-fund
                    $result = $LASTEXITCODE
                } finally {
                    $ErrorActionPreference = $previousPreference
                }
            } finally {
                Pop-Location
            }
            if ($result -ne 0) {
                throw "npm ci failed for $name (exit code $result). See npm output above."
            }
            Write-OK "$name dependencies installed from package-lock.json"
        }
    } finally {
        $env:PATH = $oldPath
        $env:npm_config_cache = $oldCache
        $env:npm_config_update_notifier = $oldNotifier
    }

    Write-Host ''
    Write-OK 'Project dependencies are ready.'
    Write-Info 'No global npm packages were installed and lockfiles were not changed.'
} catch {
    Write-Failure $_.Exception.Message
    exit 1
}
