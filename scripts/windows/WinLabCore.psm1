# Windows PowerShell Modules for Windows Home Lab

# Import configuration and logging
$scriptPath = Split-Path -Parent $PSScriptRoot
. "$scriptPath\..\config\paths-windows.ps1"

# Logging functions
function Write-WinLabLog {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $colorMap = @{
        'Info' = 'Blue'
        'Warning' = 'Yellow'
        'Error' = 'Red'
        'Success' = 'Green'
    }
    
    $color = $colorMap[$Level]
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Write-WinLabSuccess {
    param([string]$Message)
    Write-WinLabLog -Message $Message -Level 'Success'
}

function Write-WinLabInfo {
    param([string]$Message)
    Write-WinLabLog -Message $Message -Level 'Info'
}

function Write-WinLabWarning {
    param([string]$Message)
    Write-WinLabLog -Message $Message -Level 'Warning'
}

function Write-WinLabError {
    param([string]$Message)
    Write-WinLabLog -Message $Message -Level 'Error'
}

# Windows validation functions
function Test-WinLabPrivileges {
    Write-WinLabInfo "Testing Windows privileges..."
    
    # Check if running as administrator
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    
    if ($isAdmin) {
        Write-WinLabSuccess "Running as administrator"
        return $true
    } else {
        Write-WinLabWarning "Not running as administrator - some operations may fail"
        return $false
    }
}

function Test-HyperVSupport {
    Write-WinLabInfo "Testing Hyper-V support..."
    
    try {
        $hyperV = Get-ComputerInfo | Select-Object HyperV*
        $hyperVEnabled = $hyperV.VirtualizationFirmwareEnabled -eq $true
        
        if ($hyperVEnabled) {
            Write-WinLabSuccess "Hyper-V is available and enabled"
            return $true
        } else {
            Write-WinLabError "Hyper-V is not available or enabled"
            return $false
        }
    }
    catch {
        Write-WinLabError "Failed to check Hyper-V support: $($_.Exception.Message)"
        return $false
    }
}

function Test-PowerShellVersion {
    Write-WinLabInfo "Testing PowerShell version..."
    
    $version = $PSVersionTable.PSVersion
    $majorVersion = $version.Major
    
    if ($majorVersion -ge 7) {
        Write-WinLabSuccess "PowerShell $version is supported"
        return $true
    } else {
        Write-WinLabError "PowerShell $version is not supported. Requires 7.0 or higher"
        return $false
    }
}

function Install-WinLabDependencies {
    param(
        [string[]]$Packages,
        [switch]$Force
    )
    
    Write-WinLabInfo "Installing Windows Home Lab dependencies..."
    
    foreach ($package in $Packages) {
        $installed = Get-Package | Where-Object { $_.Name -eq $package }
        
        if (-not $installed -or $Force) {
            Write-WinLabInfo "Installing $package..."
            try {
                if ($package -eq "Microsoft.PowerShell") {
                    # PowerShell comes with Windows, check if core modules are available
                    $modules = @("Hyper-V", "NetTCPIP", "Storage")
                    foreach ($module in $modules) {
                        if (-not (Get-Module -Name $module -ListAvailable)) {
                            Write-WinLabInfo "Enabling $module module..."
                            Enable-WindowsOptionalFeature -Online -FeatureName $module -NoRestart
                        }
                    }
                }
                elseif ($package -eq "7zip.7zip") {
                    winget install --accept-package-agreements --accept-source-agreements 7zip.7zip
                }
                elseif ($package -eq "Git.Git") {
                    winget install --accept-package-agreements --accept-source-agreements Git.Git
                }
                else {
                    winget install --accept-package-agreements --accept-source-agreements $package
                }
                
                Write-WinLabSuccess "Installed $package"
            }
            catch {
                Write-WinLabError "Failed to install $package`: $($_.Exception.Message)"
            }
        }
        else {
            Write-WinLabInfo "$package is already installed"
        }
    }
}

function Start-WinLabService {
    param(
        [Parameter(Mandatory=$true)]
        [string]$ServiceName
    )
    
    Write-WinLabInfo "Starting service: $ServiceName"
    
    try {
        Start-Service -Name $ServiceName -ErrorAction SilentlyContinue
        Set-Service -Name $ServiceName -StartupType Automatic
        Write-WinLabSuccess "Service $ServiceName started successfully"
    }
    catch {
        Write-WinLabError "Failed to start service $ServiceName`: $($_.Exception.Message)"
        return $false
    }
    
    return $true
}

function Stop-WinLabService {
    param(
        [Parameter(Mandatory=$true)]
        [string]$ServiceName
    )
    
    Write-WinLabInfo "Stopping service: $ServiceName"
    
    try {
        Stop-Service -Name $ServiceName -Force -ErrorAction SilentlyContinue
        Write-WinLabSuccess "Service $ServiceName stopped successfully"
    }
    catch {
        Write-WinLabError "Failed to stop service $ServiceName`: $($_.Exception.Message)"
        return $false
    }
    
    return $true
}

function Test-WinLabService {
    param(
        [Parameter(Mandatory=$true)]
        [string]$ServiceName
    )
    
    try {
        $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        return $service.Status
    }
    catch {
        Write-WinLabError "Failed to get service status: $($_.Exception.Message)"
        return $null
    }
}

function New-WinLabVM {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Name,
        [int]$MemoryGB = 8,
        [int]$VCPU = 4,
        [string]$Switch = "Default Switch",
        [string]$BaseImagePath,
        [switch]$Force
    )
    
    Write-WinLabInfo "Creating Windows VM: $Name"
    
    # Validate Hyper-V is available
    if (-not (Test-HyperVSupport)) {
        Write-WinLabError "Hyper-V is required but not available"
        return $false
    }
    
    # Check if VM already exists
    $existingVM = Get-VM -Name $Name -ErrorAction SilentlyContinue
    if ($existingVM -and -not $Force) {
        Write-WinLabError "VM '$Name' already exists. Use -Force to overwrite."
        return $false
    }
    
    try {
        # Create new VM
        $vm = New-VM -Name $Name -MemoryStartupBytes ($MemoryGB * 1GB) -Generation 2 -SwitchName $Switch
        
        # Configure VM
        $vm | Set-VMProcessor -Count $VCPU
        $vm | Add-VMHardDiskDrive -Path $BaseImagePath -ControllerType SCSI
        
        # Enable guest services
        $vm | Set-VMIntegrationService -Name "Guest Service Interface" -Enabled $true
        $vm | Set-VMIntegrationService -Name "Heartbeat" -Enabled $true
        $vm | Set-VMIntegrationService -Name "Key-Value Pair Exchange" -Enabled $true
        $vm | Set-VMIntegrationService -Name "Shutdown" -Enabled $true
        $vm | Set-VMIntegrationService -Name "Time Synchronization" -Enabled $true
        $vm | Set-VMIntegrationService -Name "VSS" -Enabled $true
        
        Write-WinLabSuccess "VM '$Name' created successfully"
        
        # Start VM
        Start-VM -Name $Name
        Write-WinLabSuccess "VM '$Name' started successfully"
        
        return $vm
    }
    catch {
        Write-WinLabError "Failed to create VM '$Name'`: $($_.Exception.Message)"
        return $null
    }
}

function Remove-WinLabVM {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Name,
        [switch]$Force
    )
    
    Write-WinLabInfo "Removing Windows VM: $Name"
    
    try {
        $vm = Get-VM -Name $Name -ErrorAction SilentlyContinue
        if ($vm) {
            # Stop VM if running
            if ($vm.State -eq "Running") {
                Write-WinLabInfo "Stopping VM '$Name'..."
                Stop-VM -Name $Name -Force
            }
            
            # Remove VM
            Write-WinLabInfo "Removing VM '$Name'..."
            Remove-VM -Name $Name -Force:$Force
            
            Write-WinLabSuccess "VM '$Name' removed successfully"
            return $true
        }
        else {
            Write-WinLabWarning "VM '$Name' not found"
            return $false
        }
    }
    catch {
        Write-WinLabError "Failed to remove VM '$Name'`: $($_.Exception.Message)"
        return $false
    }
}

function Get-WinLabVMList {
    Write-WinLabInfo "Retrieving Windows Home Lab VMs..."
    
    try {
        $vms = Get-VM
        $winLabVMs = $vms | Where-Object { $_.Name -match "^($($WinLabConfig.ClientPrefix)|($($WinLabConfig.ServerPrefix))" }
        
        if ($winLabVMs) {
            Write-WinLabSuccess "Found $($winLabVMs.Count) Windows Home Lab VMs"
            return $winLabVMs
        } else {
            Write-WinLabWarning "No Windows Home Lab VMs found"
            return @()
        }
    }
    catch {
        Write-WinLabError "Failed to retrieve VM list: $($_.Exception.Message)"
        return @()
    }
}

function Set-WinLabConfiguration {
    param(
        [hashtable]$Config
    )
    
    Write-WinLabInfo "Updating Windows Home Lab configuration..."
    
    try {
        # Store configuration in registry or file
        $configPath = "$env:USERPROFILE\.winlab\config.json"
        $config | ConvertTo-Json | Out-File -FilePath $configPath -Force
        
        Write-WinLabSuccess "Configuration updated: $configPath"
        return $true
    }
    catch {
        Write-WinLabError "Failed to update configuration: $($_.Exception.Message)"
        return $false
    }
}

# Export functions for use in other scripts
Export-ModuleMember -Function Write-WinLabLog, Write-WinLabSuccess, Write-WinLabInfo, Write-WinLabWarning, Write-WinLabError
Export-ModuleMember -Function Test-WinLabPrivileges, Test-HyperVSupport, Test-PowerShellVersion
Export-ModuleMember -Function Install-WinLabDependencies, Start-WinLabService, Stop-WinLabService, Test-WinLabService
Export-ModuleMember -Function New-WinLabVM, Remove-WinLabVM, Get-WinLabVMList, Set-WinLabConfiguration