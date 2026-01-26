# macOS Host Guide (Experimental)

This guide covers running Windows Home Lab on macOS hosts using UTM and QEMU.
Linux with KVM/libvirt remains the primary supported platform.

## Quick Start Requirements

- macOS with Virtualization Framework support
- Homebrew and UTM installed
- 16 GB+ RAM (8 GB per VM recommended)
- 100 GB+ free disk space

## Install and Setup

Run the cross-platform installer with explicit platform selection:

```bash
./scripts/install.sh --platform macos
```

## Basic Usage

Use UTM for VM lifecycle management. This repository provides starter configuration
and dependency installation, but does not include full libvirt automation on macOS.

## Notes and Limitations

- macOS hosts use UTM/QEMU workflows, not libvirt.
- Feature parity with Linux automation is not guaranteed.
- Apple Silicon requires ARM64-aware tooling and images.

## References

- `scripts/install.sh`
- `config/paths-macos.conf`
- `docs/ADMINISTRATION.md`
- `docs/troubleshooting.md`
