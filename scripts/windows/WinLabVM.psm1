# Windows Home Lab - VM Creation Script

# Import WinLab modules
Import-Module WinLabCore

function New-WinLabVM {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$Name,
        
        [Parameter()]
        [int]$MemoryGB = 8,
        
        [Parameter()]
        [int]$VCPU = 4,
        
        [Parameter()]
        [string]$Switch = "Default Switch",
        
        [Parameter()]
        [string]$BaseImagePath,
        
        [switch]$Force
    )
    
    Write-WinLabInfo "Creating Windows Home Lab VM: $Name"
    
    # Validate parameters
    if (-not $Force) {
        $existingVM = Get-VM -Name $Name -ErrorAction SilentlyContinue
        if ($existingVM) {
            Write-WinLabError "VM '$Name' already exists. Use -Force to overwrite."
            return
        }
    }
    
    # Validate base image
    if (-not (Test-Path $BaseImagePath)) {
        Write-WinLabError "Base image not found: $BaseImagePath"
        return
    }
    
    try {
        # Create VM configuration
        $vm = New-VM -Name $Name -MemoryStartupBytes ($MemoryGB * 1GB) -Generation 2
        
        # Configure VM
        Set-VM -VM $vm -ProcessorCount $VCPU -DynamicMemory $true
        
        # Add network adapter
        $networkAdapter = Add-VMNetworkAdapter -VMName $Name -SwitchName $Switch -Name "Ethernet"
        
        # Add virtual hard drive
        $diskPath = Join-Path -Path $env:ProgramData -ChildPath "WinLab\VMs\$Name.vhdx"
        $vhd = New-VHD -Path $diskPath -SizeBytes (80GB) -Dynamic
        
        $hardDisk = Add-VMHardDiskDrive -VMName $Name -ControllerType SCSI -Path $vhd.Path -DiskNumber 0
        
        # Configure boot settings
        Set-VMFirmware -VMName $Name -EnableSecureBoot On -SecureBootTemplate 'MicrosoftWindows'
        
        # Start VM
        Write-WinLabInfo "Starting VM: $Name"
        Start-VM -VM $vm
        
        Write-WinLabSuccess "VM '$Name' created and started successfully!"
        Write-WinLabInfo "VM Management Commands:"
        Write-WinLabInfo "  Stop VM: Stop-VM -Name '$Name'"
        Write-WinLabInfo "  Remove VM: Remove-VM -Name '$Name' -Force"
        Write-WinLabInfo "  List VMs: Get-VM | Where-Object { $_.Name -like 'WinLab*' }"
        
        # Display VM information
        $vmInfo = Get-VM -Name $Name
        Write-Host ""
        Write-Host "VM Configuration:" -ForegroundColor Cyan
        Write-Host "  Name: $($vmInfo.Name)" -ForegroundColor White
        Write-Host "  State: $($vmInfo.State)" -ForegroundColor White
        Write-Host "  Memory: $($vmInfo.MemoryAssigned/1GB)GB" -ForegroundColor White
        Write-Host "  CPUs: $($vmInfo.ProcessorCount)" -ForegroundColor White
        Write-Host "  Network: $($vmInfo.NetworkAdapters[0].SwitchName)" -ForegroundColor White
        Write-Host "  Disk: $($hardDisk.Path)" -ForegroundColor White
        
        return $vm
    }
    catch {
        Write-WinLabError "Failed to create VM '$Name': $($_.Exception.Message)"
        return $null
    }
}

function Get-WinLabVMList {
    Write-WinLabInfo "Retrieving Windows Home Lab VMs..."
    
    try {
        $vms = Get-VM
        $winLabVMs = $vms | Where-Object { $_.Name -like 'WinLab*' }
        
        if ($winLabVMs.Count -eq 0) {
            Write-WinLabWarning "No Windows Home Lab VMs found"
            return @()
        }
        
        Write-WinLabSuccess "Found $($winLabVMs.Count) Windows Home Lab VMs:"
        
        foreach ($vm in $winLabVMs) {
            $state = $vm.State
            $memoryGB = [math]::Round($vm.MemoryAssigned/1GB, 2)
            
            Write-Host ""
            Write-Host "VM: $($vm.Name)" -ForegroundColor Cyan
            Write-Host "  State: $state" -ForegroundColor White
            Write-Host "  Memory: $memoryGB GB" -ForegroundColor White
            Write-Host "  CPUs: $($vm.ProcessorCount)" -ForegroundColor White
            Write-Host "  Network: $($vm.NetworkAdapters[0].SwitchName)" -ForegroundColor White
            
            if ($vm.HardDrives) {
                Write-Host "  Disk: $($vm.HardDrives[0].Path)" -ForegroundColor White
            }
        }
        
        return $winLabVMs
    }
    catch {
        Write-WinLabError "Failed to retrieve VM list: $($_.Exception.Message)"
        return @()
    }
}

function Remove-WinLabVM {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$Name,
        
        [switch]$Force
    )
    
    Write-WinLabInfo "Removing Windows Home Lab VM: $Name"
    
    try {
        $vm = Get-VM -Name $Name -ErrorAction SilentlyContinue
        
        if (-not $vm) {
            Write-WinLabWarning "VM '$Name' not found"
            return
        }
        
        if ($vm.State -eq 'Running' -and -not $Force) {
            Write-WinLabWarning "VM '$Name' is running. Use -Force to stop it."
            return
        }
        
        # Stop VM if running
        if ($vm.State -eq 'Running') {
            Write-WinLabInfo "Stopping VM: $Name"
            Stop-VM -Name $Name -Force:$Force
        }
        
        # Remove VM
        Write-WinLabInfo "Removing VM: $Name"
        Remove-VM -Name $Name -Force:$Force
        
        Write-WinLabSuccess "VM '$Name' removed successfully!"
    }
    catch {
        Write-WinLabError "Failed to remove VM '$Name': $($_.Exception.Message)"
    }
}

function Stop-WinLabVM {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$Name
    )
    
    Write-WinLabInfo "Stopping Windows Home Lab VM: $Name"
    
    try {
        $vm = Get-VM -Name $Name -ErrorAction SilentlyContinue
        
        if (-not $vm) {
            Write-WinLabWarning "VM '$Name' not found"
            return
        }
        
        if ($vm.State -ne 'Running') {
            Write-WinLabWarning "VM '$Name' is not running"
            return
        }
        
        Stop-VM -Name $Name -Force
        Write-WinLabSuccess "VM '$Name' stopped successfully!"
    }
    catch {
        Write-WinLabError "Failed to stop VM '$Name': $($_.Exception.Message)"
    }
}

# Export module functions
Export-ModuleMember -Function New-WinLabVM, Get-WinLabVMList, Remove-WinLabVM, Stop-WinLabVM