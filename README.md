# Windows Home Lab

![Status](https://img.shields.io/badge/status-active-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)
![CI](https://github.com/E7H31234L/Windows-Home-Lab/actions/workflows/build-test.yml/badge.svg)
![Security](https://github.com/E7H31234L/Windows-Home-Lab/actions/workflows/security.yml/badge.svg)

Build disposable Windows VMs for safe testing, Active Directory practice, and development
in an isolated home lab environment.

Project board: <https://github.com/users/E7H31234L/projects/2>

## Overview

Windows Home Lab automates the creation of Windows base images and disposable
VM clones.
It is designed to keep your host clean, make experiments repeatable, and enforce
sane defaults for isolation and resource usage.

Primary host support targets Linux with KVM/libvirt. Windows and macOS include
experimental setup helpers and basic workflows, but the full VM lifecycle automation
is implemented for libvirt on Linux.

## Key Features

- Base image workflow with sysprep and read-only locking
- Disposable child VMs with safe defaults and validation
- Cross-platform configuration files for consistent defaults
- ISO downloader with resume and multi-threaded support
- Security checks for input, paths, groups, and dependencies

## Architecture and Workflow

1. Install host dependencies and validate KVM/libvirt.
1. Download ISOs (Windows and VirtIO drivers).
1. Build and sysprep base images, then lock them read-only.
1. Create disposable child VMs from base images.
1. Manage lifecycle: list, start, stop, cleanup.
1. Refresh base images periodically with security updates.

## Host Requirements

Linux (recommended):

- Ubuntu 20.04+ or comparable distro with KVM/libvirt
- Intel VT-x or AMD-V enabled
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space

Windows (experimental):

- Windows 11+ with Hyper-V enabled
- PowerShell 7+ and winget

macOS (experimental):

- macOS with Virtualization Framework support
- Homebrew and UTM

## Quick Start (Linux)

System requirements:

- Ubuntu 20.04+ or comparable distro with KVM/libvirt
- Intel VT-x or AMD-V enabled
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space
- Internet access for ISO downloads

Install dependencies and configure libvirt:

```bash
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system virtinst ovmf \
  virt-manager aria2
sudo usermod -aG kvm,libvirt $USER
newgrp libvirt
sudo systemctl enable --now libvirtd virtlogd
```

Clone and run the installer:

```bash
git clone https://github.com/E7H31234L/windows-home-lab.git
cd windows-home-lab
./scripts/install.sh
```

Download ISOs and create base images:

```bash
./scripts/utilities/enhanced-downloader.sh 1
./scripts/utilities/enhanced-downloader.sh 2
./scripts/utilities/enhanced-downloader.sh 4
./scripts/create-base/create-win11-base.sh
./scripts/create-base/create-win-server-base.sh
```

If you download a server ISO, ensure `WINSRV_ISO_NAME` in `config/paths.conf`
matches the filename.

Create disposable VMs:

```bash
./scripts/create-vm/create-win11-client.sh --name "Test-Win11"
./scripts/create-vm/create-win-server.sh --name "AD-Server-01"
```

List and clean up VMs:

```bash
./scripts/utilities/list-vms.sh
./scripts/utilities/cleanup-vms.sh --all
```

## Windows Host Setup (Experimental)

Quick start requirements:

- Windows 11+ with Hyper-V enabled
- PowerShell 7+ and winget
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space

Note: Windows host support uses Hyper-V workflows and does not include the full
libvirt automation stack.

Run the PowerShell setup script:

```powershell
pwsh ./scripts/windows/setup-winlab.ps1
```

Module examples:

```powershell
Import-Module WinLabCore
New-WinLabVM -Name "WinLab-01" -MemoryGB 8 -VCPU 4
Get-WinLabVMList
```

If you want to run the installer with explicit platform selection:

```powershell
bash ./scripts/install.sh --platform windows
```

## macOS Host Setup (Experimental)

Quick start requirements:

- macOS with Virtualization Framework support
- Homebrew and UTM installed
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space

Note: macOS support focuses on UTM/QEMU setup helpers and does not include the full
libvirt automation stack.

Install dependencies and run the macOS setup:

```bash
./scripts/install.sh --platform macos
```

## Configuration

Primary configuration is in `config/paths.conf`. Platform overrides are in:

- `config/paths-linux.conf`
- `config/paths-windows.conf`
- `config/paths-macos.conf`

Common settings:

- VM memory and vCPU defaults
- libvirt paths for base/child images and ISOs
- network model and graphics defaults
- ISO file names and download settings
- server ISO naming via `WINSRV_ISO_NAME`

## Modules and Scripts

Core bash workflows:

- `scripts/install.sh`: dependency installation and validation
- `scripts/create-base/create-win11-base.sh`: Windows 11 base image
- `scripts/create-base/create-win-server-base.sh`: Windows Server base image
- `scripts/create-vm/create-win11-client.sh`: Windows 11 VM creation
- `scripts/create-vm/create-win-server.sh`: Windows Server VM creation
- `scripts/utilities/enhanced-downloader.sh`: ISO downloader
- `scripts/utilities/list-vms.sh`: list VMs
- `scripts/utilities/cleanup-vms.sh`: cleanup VMs

Windows PowerShell modules:

- `scripts/windows/WinLabCore.psm1`: core functions and validation
- `scripts/windows/WinLabVM.psm1`: VM lifecycle wrappers
- `scripts/windows/setup-winlab.ps1`: Windows host setup

## Security Notes

- Do not run scripts as root. Use a regular user with sudo where needed.
- Keep base images read-only and refresh them regularly.
- Use NAT or isolated networks for sensitive testing.
- Follow the security guidance in `docs/security.md`.

## Documentation

- `docs/README.md`: documentation index
- `docs/ADMINISTRATION.md`: operational procedures
- `docs/security.md`: security guidance and hardening
- `docs/troubleshooting.md`: issue resolution and diagnostics
- `docs/windows.md`: Windows host guide
- `docs/macos.md`: macOS host guide

## Contributing

See `CONTRIBUTING.md` for development workflow, code style, and review process.

## Support

Use `SUPPORT.md` for support channels and issue reporting guidance.

## License

MIT License. See `LICENSE`.
