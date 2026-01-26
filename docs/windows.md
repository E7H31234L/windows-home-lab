# Windows Host Guide (Experimental)

This guide covers running Windows Home Lab on Windows hosts using Hyper-V.
Linux with KVM/libvirt remains the primary supported platform.

## Quick Start Requirements

- Windows 11+ with Hyper-V enabled
- PowerShell 7+
- winget
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space

## Install and Setup

Run the Windows setup script from PowerShell:

```powershell
pwsh ./scripts/windows/setup-winlab.ps1
```

Optional: run the cross-platform installer with explicit platform selection:

```powershell
bash ./scripts/install.sh --platform windows
```

## Basic Usage

Import the module and create a VM:

```powershell
Import-Module WinLabCore
New-WinLabVM -Name "WinLab-01" -MemoryGB 8 -VCPU 4
```

List or remove VMs:

```powershell
Get-WinLabVMList
Remove-WinLabVM -Name "WinLab-01" -Force
```

## Notes and Limitations

- Windows hosts use Hyper-V workflows, not libvirt.
- Feature parity with Linux automation is not guaranteed.
- Ensure Hyper-V and required Windows features are enabled.

## References

- `scripts/windows/setup-winlab.ps1`
- `scripts/windows/WinLabCore.psm1`
- `scripts/windows/WinLabVM.psm1`
- `docs/ADMINISTRATION.md`
- `docs/troubleshooting.md`
