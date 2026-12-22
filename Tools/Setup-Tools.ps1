#requires -Version 5.1
<#
.SYNOPSIS
  Bootstrap the DBMS-Project portable Windows x64 tools from official ZIP downloads.
.DESCRIPTION
  Installs or reuses PostgreSQL, Node.js, VS Code, and DbGate into
  <repository>\DBMS_ToolsPackage. Keeps Server.conf unchanged and backs up the existing Server.cmd before
  replacing it with a newer controller from the repository. Does not install a Windows service, run initdb, or modify PATH.
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Tools.ps1
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Tools.ps1 -Check
.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\Setup-Tools.ps1 -Only PostgreSQL,DbGate
#>
[CmdletBinding()]
param(
    [string]$Only = 'All',
    [string]$PackageRoot,
    [switch]$Check
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Success([string]$Message) { Write-Host "[ OK ] $Message" -ForegroundColor Green }
function Write-Failure([string]$Message) { Write-Host "[FAIL] $Message" -ForegroundColor Red }

function Require-Platform {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or
        -not [Environment]::Is64BitOperatingSystem) {
        throw 'This bootstrap is designed for Windows x64 only.'
    }
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
}

function Get-SafeDestination([string]$Root, [string]$RelativePath) {
    $fullRoot = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $fullPath = [IO.Path]::GetFullPath((Join-Path $Root $RelativePath))
    if (-not $fullPath.StartsWith($fullRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Unsafe destination in tools-manifest.json: $RelativePath"
    }
    return $fullPath
}

function Test-RequiredFiles([string]$Directory, [string[]]$RequiredFiles) {
    foreach ($relative in $RequiredFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $Directory $relative) -PathType Leaf)) {
            return $false
        }
    }
    return $true
}

function Get-ArchiveRoot([string]$Extracted, [string[]]$RequiredFiles) {
    # ZIP formats differ: EDB and Node have a wrapper folder; VS Code/DbGate may not.
    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add($Extracted)
    foreach ($first in @(Get-ChildItem -LiteralPath $Extracted -Directory -Force)) {
        $candidates.Add($first.FullName)
        foreach ($second in @(Get-ChildItem -LiteralPath $first.FullName -Directory -Force)) {
            $candidates.Add($second.FullName)
        }
    }
    foreach ($candidate in $candidates) {
        if (Test-RequiredFiles $candidate $RequiredFiles) { return $candidate }
    }
    throw "Archive does not contain the expected executables: $($RequiredFiles -join ', ')"
}

function Get-ExpectedHash([string]$Name, $Specification) {
    if ($Specification.PSObject.Properties.Name -contains 'sha256') {
        $hash = [string]$Specification.sha256
    } elseif ($Specification.PSObject.Properties.Name -contains 'sha256MetadataUrl') {
        Write-Info "Checking Microsoft's signed release metadata for $Name ..."
        $metadata = Invoke-RestMethod -Uri ([string]$Specification.sha256MetadataUrl) `
            -MaximumRedirection 10 -TimeoutSec 60 -ErrorAction Stop
        if ([string]$metadata.productVersion -ne [string]$Specification.version) {
            throw "VS Code metadata version mismatch (expected $($Specification.version))."
        }
        $hash = [string]$metadata.sha256hash
    } else {
        throw "No SHA-256 is configured for $Name."
    }
    if ($hash -notmatch '^[a-fA-F0-9]{64}$') {
        throw "Invalid or unavailable SHA-256 for $Name. No unchecked download will be installed."
    }
    return $hash.ToLowerInvariant()
}

function Assert-ZipPathsSafe([string]$ZipPath, [string]$ExtractionDirectory) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $root = [IO.Path]::GetFullPath($ExtractionDirectory).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
        foreach ($entry in $zip.Entries) {
            $name = $entry.FullName.Replace('/', '\')
            if ($name.StartsWith('\') -or $name -match '^[A-Za-z]:') {
                throw "Unsafe archive path: $($entry.FullName)"
            }
            $destination = [IO.Path]::GetFullPath((Join-Path $ExtractionDirectory $name))
            if (-not $destination.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Unsafe archive path: $($entry.FullName)"
            }
        }
    } finally {
        $zip.Dispose()
    }
}

function Install-PortableTool([string]$Name, $Specification, [string]$Root, [string]$WorkDirectory) {
    $target = Get-SafeDestination $Root ([string]$Specification.destination)
    $files = [string[]]@($Specification.requiredFiles)

    if (Test-RequiredFiles $target $files) {
        Write-Success "$Name already exists at $target (kept unchanged)."
        if ($Name -eq 'VSCode') {
            $portableData = Join-Path $target 'data'
            if (-not (Test-Path -LiteralPath $portableData)) {
                New-Item -ItemType Directory -Path $portableData -Force | Out-Null
                Write-Info 'VS Code portable data/ directory created.'
            }
        }
        return
    }

    $keepVSCodeData = $false
    if (Test-Path -LiteralPath $target) {
        $existing = @(Get-ChildItem -LiteralPath $target -Force)
        if ($Name -eq 'VSCode' -and $existing.Count -eq 1 -and
            $existing[0].PSIsContainer -and $existing[0].Name -eq 'data') {
            $keepVSCodeData = $true
        } elseif ($existing.Count -gt 0) {
            throw "$Name has an incomplete/nonstandard folder: $target. Nothing was overwritten. Inspect or move this folder manually, then retry."
        }
    }

    # Resolve expected digest before downloading a large archive.
    $expected = Get-ExpectedHash $Name $Specification
    Write-Info "Downloading $Name $($Specification.version) ..."
    $download = Join-Path $WorkDirectory "$Name.zip"
    Invoke-WebRequest -Uri ([string]$Specification.url) -OutFile $download `
        -UseBasicParsing -MaximumRedirection 10 -TimeoutSec 3600 -ErrorAction Stop

    $actual = (Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) {
        throw "$Name SHA-256 mismatch! Expected $expected, got $actual. File will not be extracted."
    }
    Write-Success "$Name archive SHA-256 verified."

    $extracted = Join-Path $WorkDirectory "${Name}-extracted"
    New-Item -ItemType Directory -Path $extracted -Force | Out-Null
    Assert-ZipPathsSafe $download $extracted
    [IO.Compression.ZipFile]::ExtractToDirectory($download, $extracted)
    $source = Get-ArchiveRoot $extracted $files

    $targetParent = Split-Path -Parent $target
    New-Item -ItemType Directory -Path $targetParent -Force | Out-Null
    if ($keepVSCodeData) {
        # Preserve a pre-existing portable data directory. Only new files are moved in.
        foreach ($item in @(Get-ChildItem -LiteralPath $source -Force)) {
            if ($item.Name -eq 'data') { continue }
            Move-Item -LiteralPath $item.FullName -Destination $target -ErrorAction Stop
        }
    } else {
        if (Test-Path -LiteralPath $target) {
            Remove-Item -LiteralPath $target -Force # Only reached for an empty directory.
        }
        Move-Item -LiteralPath $source -Destination $target -ErrorAction Stop
    }
    if (-not (Test-RequiredFiles $target $files)) {
        throw "$Name extraction finished, but expected executable files are missing."
    }
    if ($Name -eq 'VSCode') {
        New-Item -ItemType Directory -Path (Join-Path $target 'data') -Force | Out-Null
    }
    Write-Success "$Name installed to $target"
}

function Copy-ServerFiles([string]$ToolsDirectory, [string]$Root) {
    $serverDir = Join-Path $Root 'Server-Side'
    New-Item -ItemType Directory -Path $serverDir -Force | Out-Null

    # The controller is code distributed with the repository; update it safely.
    # Preserve the previous controller as a timestamped backup if it differs.
    $controllerSource = Join-Path $ToolsDirectory 'Server.cmd'
    $controllerDest = Join-Path $serverDir 'Server.cmd'
    if (-not (Test-Path -LiteralPath $controllerSource -PathType Leaf)) {
        throw 'Tools/Server.cmd is missing.'
    }
    if (Test-Path -LiteralPath $controllerDest -PathType Leaf) {
        $sourceHash = (Get-FileHash -LiteralPath $controllerSource -Algorithm SHA256).Hash
        $destHash = (Get-FileHash -LiteralPath $controllerDest -Algorithm SHA256).Hash
        if ($sourceHash -ne $destHash) {
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
            $backup = Join-Path $serverDir "Server.cmd.backup-$stamp"
            Copy-Item -LiteralPath $controllerDest -Destination $backup -ErrorAction Stop
            Copy-Item -LiteralPath $controllerSource -Destination $controllerDest -Force -ErrorAction Stop
            Write-Success "Updated Server.cmd (previous copy saved as $([IO.Path]::GetFileName($backup)))"
        } else {
            Write-Info 'Server.cmd is up to date.'
        }
    } else {
        Copy-Item -LiteralPath $controllerSource -Destination $controllerDest -ErrorAction Stop
        Write-Success 'Created Server-Side/Server.cmd'
    }

    # The config is user data. Never overwrite it, even on tool upgrades.
    $configSource = Join-Path $ToolsDirectory 'Server.conf'
    $configDest = Join-Path $serverDir 'Server.conf'
    if (-not (Test-Path -LiteralPath $configSource -PathType Leaf)) {
        throw 'Tools/Server.conf is missing.'
    }
    if (-not (Test-Path -LiteralPath $configDest)) {
        Copy-Item -LiteralPath $configSource -Destination $configDest -ErrorAction Stop
        Write-Success 'Created Server-Side/Server.conf'
    } else {
        Write-Info 'Preserved existing Server-Side/Server.conf'
    }

    foreach ($directory in @('Data', 'Logs')) {
        New-Item -ItemType Directory -Path (Join-Path $serverDir $directory) -Force | Out-Null
    }
}
try {
    Require-Platform
    $toolsDirectory = $PSScriptRoot
    $repositoryRoot = Split-Path -Parent $toolsDirectory
    if ([string]::IsNullOrWhiteSpace($PackageRoot)) {
        $PackageRoot = Join-Path $repositoryRoot 'DBMS_ToolsPackage'
    }
    $PackageRoot = [IO.Path]::GetFullPath($PackageRoot)
    $manifestPath = Join-Path $toolsDirectory 'tools-manifest.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.schemaVersion -ne 1 -or $manifest.targetPlatform -ne 'windows-x64') {
        throw 'Unsupported tools-manifest.json schema or platform.'
    }
    $names = @('PostgreSQL', 'NodeJS', 'VSCode', 'DbGate')
    # CSV string is compatible with powershell.exe -File (array arguments are not).
    $selected = @($Only.Split(',') | ForEach-Object { $_.Trim() })
    foreach ($item in $selected) {
        if (@('All', 'PostgreSQL', 'NodeJS', 'VSCode', 'DbGate') -notcontains $item) {
            throw "Invalid -Only value: $item"
        }
    }
    if ($selected -notcontains 'All') {
        $names = @($names | Where-Object { $selected -contains $_ })
    }
    Write-Info "Portable package: $PackageRoot"

    if ($Check) {
        $missing = 0
        foreach ($name in $names) {
            $spec = $manifest.tools.$name
            $target = Get-SafeDestination $PackageRoot ([string]$spec.destination)
            if (Test-RequiredFiles $target ([string[]]@($spec.requiredFiles))) {
                Write-Success "$name : PRESENT ($target)"
            } else {
                Write-Failure "$name : MISSING ($target)"
                $missing++
            }
        }
        if ($missing -gt 0) { exit 1 }
        exit 0
    }

    New-Item -ItemType Directory -Path $PackageRoot -Force | Out-Null
    $stageRoot = Join-Path $repositoryRoot '.tool-bootstrap-stage'
    New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null
    $work = Join-Path $stageRoot ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work -Force | Out-Null
    try {
        foreach ($name in $names) {
            Install-PortableTool $name $manifest.tools.$name $PackageRoot $work
        }
        Copy-ServerFiles $toolsDirectory $PackageRoot
    } finally {
        if (Test-Path -LiteralPath $work) {
            Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ((Test-Path -LiteralPath $stageRoot) -and -not @(Get-ChildItem -LiteralPath $stageRoot -Force)) {
            Remove-Item -LiteralPath $stageRoot -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Host ''
    Write-Success 'Selected portable tools are ready.'
    Write-Info 'PostgreSQL data is not initialized automatically. Run Server.cmd init once.'
    Write-Info 'Then run Server.cmd start and install the fnms database with psql (README-SETUP.md).'
    Write-Info 'Next: Tools\Setup-Project.ps1 restores Backend and Frontend npm dependencies.'
    Write-Info 'No Windows services, PATH changes or project npm dependencies were created.'
} catch {
    Write-Failure $_.Exception.Message
    exit 1
}
