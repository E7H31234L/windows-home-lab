# Windows Host Support - Implementation Plan

## 🎯 Overview

Extend Windows Home Lab to support Windows 10/11 hosts using PowerShell Core and Hyper-V, providing the same functionality as the Linux version while leveraging Windows-native virtualization capabilities.

---

## 🏗️ Architecture

### Technology Stack
- **PowerShell Core 7.0+** - Cross-platform scripting engine
- **Hyper-V** - Native Windows virtualization
- **Windows Subsystem for Linux 2 (WSL2)** - Alternative backend
- **Docker Desktop** - Containerized VM option
- **Winget/Chocolatey** - Package management

### Directory Structure
```
windows-host/
├── scripts/
│   ├── common/              # Shared PowerShell modules
│   │   ├── Validation.psm1
│   │   ├── Logging.psm1
│   │   └── Config.psm1
│   ├── create-base/         # Base image creation
│   │   ├── New-Win11BaseImage.ps1
│   │   └── New-WinServerBaseImage.ps1
│   ├── create-vm/          # VM creation
│   │   ├── New-Win11ClientVM.ps1
│   │   └── New-WinServerVM.ps1
│   └── utilities/          # Management tools
│       ├── Start-WinLabDownloader.ps1
│       ├── Get-WinLabVMs.ps1
│       └── Remove-WinLabVMs.ps1
├── config/
│   └── paths-config.ps1     # Windows-specific configuration
├── install/                 # Installation scripts
│   ├── Install-Prerequisites.ps1
│   └── Setup-WinLab.ps1
└── docs/
    ├── windows-setup.md
    └── troubleshooting-windows.md
```

---

## 🔧 Core PowerShell Modules

### Validation.psm1
```powershell
# Windows Home Lab Validation Module
function Test-AdminPrivileges {
    [CmdletBinding()]
    param()
    
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-HyperVInstalled {
    [CmdletBinding()]
    param()
    
    try {
        $hyperV = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V
        return $hyperV.State -eq 'Enabled'
    }
    catch {
        return $false
    }
}

function Test-PowerShellVersion {
    [CmdletBinding()]
    param()
    
    $version = $PSVersionTable.PSVersion
    return $version.Major -ge 7
}

function Test-VirtualizationEnabled {
    [CmdletBinding()]
    param()
    
    try {
        $hyperv = Get-ComputerInfo -Property "HyperV*"
        return $hyperv.HypervisorPresent -eq $true
    }
    catch {
        return $false
    }
}
```

### Logging.psm1
```powershell
# Windows Home Lab Logging Module
function Write-WinLabLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,
        
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        'Info'    { 'White' }
        'Warning' { 'Yellow' }
        'Error'   { 'Red' }
        'Success' { 'Green' }
    }
    
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
    
    # Also log to file
    $logPath = Join-Path $env:USERPROFILE "WinLabLogs"
    if (-not (Test-Path $logPath)) {
        New-Item -Path $logPath -ItemType Directory -Force | Out-Null
    }
    
    $logFile = Join-Path $logPath "WinLab-$(Get-Date -Format 'yyyyMMdd').log"
    "[$timestamp] [$Level] $Message" | Out-File -FilePath $logFile -Append
}
```

---

## 🚀 Installation Script

### Install-Prerequisites.ps1
```powershell
<#
.SYNOPSIS
    Install Windows Home Lab prerequisites
.DESCRIPTION
    Installs Hyper-V, PowerShell Core, and other required components
#>

# Requires -RunAsAdministrator

param(
    [switch]$Force,
    [switch]$IncludeWSL2,
    [switch]$IncludeDocker
)

function Install-HyperV {
    Write-WinLabLog "Installing Hyper-V..." -Level Info
    
    try {
        Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All -NoRestart
        Write-WinLabLog "Hyper-V installation completed. Reboot required." -Level Success
    }
    catch {
        Write-WinLabLog "Failed to install Hyper-V: $($_.Exception.Message)" -Level Error
    }
}

function Install-PowerShellCore {
    Write-WinLabLog "Installing PowerShell Core..." -Level Info
    
    try {
        winget install Microsoft.PowerShell --accept-source-agreements --accept-package-agreements
        Write-WinLabLog "PowerShell Core installation completed" -Level Success
    }
    catch {
        Write-WinLabLog "Failed to install PowerShell Core: $($_.Exception.Message)" -Level Error
    }
}

function Install-WinLabDependencies {
    Write-WinLabLog "Installing Windows Home Lab dependencies..." -Level Info
    
    $dependencies = @(
        'Microsoft.PowerShell',
        '7zip.7zip',
        'Git.Git'
    )
    
    foreach ($dep in $dependencies) {
        try {
            winget install $dep --accept-source-agreements --accept-package-agreements
            Write-WinLabLog "Installed $dep successfully" -Level Success
        }
        catch {
            Write-WinLabLog "Failed to install $dep: $($_.Exception.Message)" -Level Warning
        }
    }
}

# Main execution
if (-not (Test-AdminPrivileges)) {
    Write-WinLabLog "This script requires administrator privileges" -Level Error
    exit 1
}

Write-WinLabLog "Starting Windows Home Lab prerequisites installation..." -Level Info

Install-HyperV
Install-PowerShellCore
Install-WinLabDependencies

if ($IncludeWSL2) {
    Write-WinLabLog "Installing WSL2..." -Level Info
    wsl --install
}

if ($IncludeDocker) {
    Write-WinLabLog "Installing Docker Desktop..." -Level Info
    winget install Docker.DockerDesktop --accept-source-agreements --accept-package-agreements
}

Write-WinLabLog "Prerequisites installation completed. Please reboot your system." -Level Success
```

---

## 🎮 VM Creation Scripts

### New-Win11ClientVM.ps1
```powershell
<#
.SYNOPSIS
    Create Windows 11 Client VM on Windows host
.DESCRIPTION
    Creates a disposable Windows 11 VM using Hyper-V from base image
.PARAMETER Name
    Custom name for the VM (default: auto-generated)
.PARAMETER Memory
    Memory in GB (default: 8)
.PARAMETER CPUs
    Number of CPU cores (default: 4)
.PARAMETER Switch
    Virtual switch name (default: "Default Switch")
#>

param(
    [string]$Name,
    [int]$Memory = 8,
    [int]$CPUs = 4,
    [string]$Switch = "Default Switch"
)

# Import modules
Import-Module "$PSScriptRoot/../common/Validation.psm1"
Import-Module "$PSScriptRoot/../common/Logging.psm1"
Import-Module "$PSScriptRoot/../../config/paths-config.ps1"

function New-WinLabVM {
    [CmdletBinding()]
    param(
        [string]$VMName,
        [int]$VMMemory,
        [int]$VMCPUs,
        [string]$VMSwitch,
        [string]$BaseImagePath
    )
    
    try {
        Write-WinLabLog "Creating VM: $VMName" -Level Info
        
        # Create VM
        $vm = New-VM -Name $VMName -MemoryStartupBytes ($VMMemory * 1GB) -Generation 2 -SwitchName $VMSwitch
        Write-WinLabLog "VM created successfully" -Level Success
        
        # Configure CPU
        Set-VMProcessor -VMName $VMName -Count $VMCPUs
        Write-WinLabLog "Configured $VMCPUs CPU cores" -Level Info
        
        # Add virtual DVD drive for VirtIO drivers
        Add-VMDvdDrive -VMName $VMName -Path $WinLabConfig.VirtIOIsoPath
        
        # Connect base image disk
        $diskPath = Join-Path $WinLabConfig.VMImagesPath "$VMName.vhdx"
        Copy-Item -Path $BaseImagePath -Destination $diskPath
        Add-VMHardDiskDrive -VMName $VMName -Path $diskPath
        
        # Configure secure boot
        Set-VMFirmware -VMName $VMName -EnableSecureBoot On -SecureBootTemplate 'MicrosoftWindows'
        
        # Configure TPM
        Set-VMKeyProtector -VMName $VMName -NewLocalKeyProtector
        Enable-VMTPM -VMName $VMName
        
        # Configure integration services
        Enable-VMIntegrationService -VMName $VMName -Name "Guest Service Interface"
        Enable-VMIntegrationService -VMName $VMName -Name "Heartbeat"
        Enable-VMIntegrationService -VMName $VMName -Name "Key-Value Pair Exchange"
        Enable-VMIntegrationService -VMName $VMName -Name "Shutdown"
        Enable-VMIntegrationService -VMName $VMName -Name "Time Synchronization"
        Enable-VMIntegrationService -VMName $VMName -Name "VSS"
        
        Write-WinLabLog "VM configuration completed for $VMName" -Level Success
        
        # Start VM
        Start-VM -Name $VMName
        Write-WinLabLog "VM started: $VMName" -Level Info
        
        # Open VM window
        vmconnect.exe localhost $VMName
        
    }
    catch {
        Write-WinLabLog "Failed to create VM $VMName : $($_.Exception.Message)" -Level Error
        throw
    }
}

# Main execution
try {
    # Validate prerequisites
    if (-not (Test-HyperVInstalled)) {
        Write-WinLabLog "Hyper-V is not installed or enabled" -Level Error
        exit 1
    }
    
    if (-not (Test-PowerShellVersion)) {
        Write-WinLabLog "PowerShell 7.0+ is required" -Level Error
        exit 1
    }
    
    # Generate VM name if not provided
    if (-not $Name) {
        $timestamp = Get-Date -Format "HH-mm-ss"
        $Name = "$($WinLabConfig.ClientPrefix)-$timestamp"
    }
    
    # Check if VM already exists
    if (Get-VM -Name $Name -ErrorAction SilentlyContinue) {
        Write-WinLabLog "VM '$Name' already exists" -Level Error
        exit 1
    }
    
    # Validate base image
    $baseImagePath = Join-Path $WinLabConfig.BaseImagesPath $WinLabConfig.Win11BaseImage
    if (-not (Test-Path $baseImagePath)) {
        Write-WinLabLog "Base image not found: $baseImagePath" -Level Error
        Write-WinLabLog "Please run New-Win11BaseImage.ps1 first" -Level Info
        exit 1
    }
    
    # Create VM
    New-WinLabVM -VMName $Name -VMMemory $Memory -VMCPUs $CPUs -VMSwitch $Switch -BaseImagePath $baseImagePath
    
    Write-WinLabLog "Windows 11 Client VM '$Name' created successfully!" -Level Success
}
catch {
    Write-WinLabLog "VM creation failed: $($_.Exception.Message)" -Level Error
    exit 1
}
```

---

## 📁 Configuration File

### paths-config.ps1
```powershell
# Windows Home Lab Configuration for Windows Hosts

# Global configuration object
$Global:WinLabConfig = [PSCustomObject]@{
    # Base Paths
    BaseImagesPath = "$env:PROGRAMDATA\WinLab\BaseImages"
    VMImagesPath   = "$env:PROGRAMDATA\WinLab\VMImages"
    ISOPath        = "$env:PROGRAMDATA\WinLab\ISOs"
    LogPath        = "$env:USERPROFILE\WinLabLogs"
    
    # VM Defaults
    DefaultMemoryGB = 8
    DefaultCPUs     = 4
    DefaultSwitch   = "Default Switch"
    
    # VM Naming
    ClientPrefix = "Win11"
    ServerPrefix = "WinSrv"
    
    # ISO Files
    Win11ISO        = "26100.1742.240906-0331.ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso"
    WinServerISO    = "INSERT_SERVER_ISO_NAME"
    VirtIOISO       = "virtio-win.iso"
    
    # Download URLs
    Win11DownloadURL     = "https://go.microsoft.com/fwlink/?linkid=2289031&clcid=0x409&culture=en-us&country=us"
    WinServerDownloadURL = "https://go.microsoft.com/fwlink/?linkid=2293312&clcid=0x409&culture=en-us&country=us"
    VirtIODownloadURL    = "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.271-1/virtio-win.iso"
    
    # Base Images
    Win11BaseImage     = "win11-base.vhdx"
    WinServerBaseImage = "win-server-base.vhdx"
}

# Create directories if they don't exist
foreach ($path in @($WinLabConfig.BaseImagesPath, $WinLabConfig.VMImagesPath, $WinLabConfig.ISOPath, $WinLabConfig.LogPath)) {
    if (-not (Test-Path $path)) {
        New-Item -Path $path -ItemType Directory -Force | Out-Null
    }
}

# Export configuration
Export-ModuleMember -Variable WinLabConfig
```

---

## 🔧 Management Scripts

### Get-WinLabVMs.ps1
```powershell
<#
.SYNOPSIS
    List all Windows Home Lab VMs
.DESCRIPTION
    Displays status and information for all WinLab VMs
#>

Import-Module "$PSScriptRoot/../common/Validation.psm1"
Import-Module "$PSScriptRoot/../common/Logging.psm1"
Import-Module "$PSScriptRoot/../../config/paths-config.ps1"

function Get-WinLabVMStatus {
    [CmdletBinding()]
    param(
        [string]$VMName = "*"
    )
    
    try {
        $vms = Get-VM -Name "$($WinLabConfig.ClientPrefix)-$VMName" -ErrorAction SilentlyContinue
        $vms += Get-VM -Name "$($WinLabConfig.ServerPrefix)-$VMName" -ErrorAction SilentlyContinue
        
        $vmInfo = foreach ($vm in $vms) {
            $status = switch ($vm.State) {
                'Running'   { '🟢 Running' }
                'Off'       { '🔴 Off' }
                'Saved'     { '⏸️ Saved' }
                'Paused'     { '⏸️ Paused' }
                default      { "❓ $($vm.State)" }
            }
            
            [PSCustomObject]@{
                Name = $vm.Name
                Status = $status
                Memory = "{0:N0} GB" -f ($vm.MemoryStartup / 1GB)
                CPUs = $vm.ProcessorCount
                Uptime = if ($vm.Uptime) { $vm.Uptime.ToString('dd\:hh\:mm') } else { 'N/A' }
                State = $vm.State
            }
        }
        
        return $vmInfo
    }
    catch {
        Write-WinLabLog "Failed to get VM status: $($_.Exception.Message)" -Level Error
        return @()
    }
}

# Main execution
try {
    $vmList = Get-WinLabVMStatus
    
    if ($vmList.Count -eq 0) {
        Write-WinLabLog "No Windows Home Lab VMs found" -Level Info
        exit 0
    }
    
    Write-WinLabLog "Windows Home Lab VM Status:" -Level Info
    Write-Host ""
    
    $vmList | Format-Table -AutoSize
    
    Write-Host ""
    Write-WinLabLog "Total VMs: $($vmList.Count)" -Level Info
    Write-WinLabLog "Running: $($vmList.Where({$_.State -eq 'Running'}).Count)" -Level Info
    Write-WinLabLog "Stopped: $($vmList.Where({$_.State -eq 'Off'}).Count)" -Level Info
}
catch {
    Write-WinLabLog "Failed to list VMs: $($_.Exception.Message)" -Level Error
    exit 1
}
```

---

## 📦 Installation & Setup

### One-click Setup
```powershell
# Install Windows Home Lab on Windows Host
Invoke-WebRequest -Uri "https://github.com/E7H31234L/Windows-Home-Lab/raw/main/windows-host/install/Setup-WinLab.ps1" -OutFile "Setup-WinLab.ps1"
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
.\Setup-WinLab.ps1
```

### Features
- **Automatic prerequisite detection** and installation
- **Windows-native virtualization** with Hyper-V
- **PowerShell Core compatibility** for cross-platform scripts
- **Integration with Windows security** features
- **Native Windows installer** for easy distribution

---

## 🎯 Benefits Over Linux Version

1. **Native Integration** - Seamlessly integrates with Windows security and management
2. **Better Performance** - Native Hyper-V virtualization
3. **Enterprise Ready** - Compatible with Windows Server environments
4. **Familiar Interface** - PowerShell is standard for Windows administrators
5. **WSL2 Compatibility** - Can leverage existing Linux scripts if needed

---

## 🚀 Migration Path

### From Linux to Windows
1. **Export existing base images** from Linux
2. **Convert to VHDX format** for Hyper-V compatibility
3. **Import to Windows Host** using migration scripts
4. **Update configuration** for Windows paths and settings

### Hybrid Deployment
1. **Shared storage** using SMB or NFS
2. **Cross-platform management** through web interface
3. **Unified naming** and configuration standards
4. **Mixed workload** distribution based on requirements

This implementation provides a robust, Windows-native solution while maintaining compatibility and feature parity with the existing Linux version.