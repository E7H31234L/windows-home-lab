# Windows Home Lab Security Guide

## 🔒 Security Overview

This project creates disposable Windows VMs for testing and development. Follow these security practices to ensure safe operation.

## 🚨 Critical Security Considerations

### Sudo and Privileges
- **Never run scripts as root directly** - always as regular user with sudo
- Scripts validate sudo access automatically
- All operations require elevated privileges for libvirt management

### Network Isolation
- VMs use default NAT network by default
- Consider creating isolated networks for sensitive testing
- Never bridge VMs to production networks without security review

### Base Image Security
- Base images are set read-only after creation
- Never boot directly from base images (use child VMs)
- Regularly update base images with security patches

### Data Protection
- All sensitive data in VMs is disposable by design
- Move important data to host before VM destruction
- Consider encrypted storage for sensitive test data

## 🛡️ Recommended Security Hardening

### Host Security
```bash
# 1. Regular system updates
sudo apt update && sudo apt upgrade -y

# 2. Enable firewall
sudo ufw enable
sudo ufw allow ssh
sudo ufw allow from 192.168.122.0/24  # libvirt network

# 3. Secure libvirt
sudo chmod 750 /var/lib/libvirt
sudo chmod 750 /var/lib/libvirt/images
```

### VM Security Policies
1. **Strong passwords** for all local accounts in VMs
2. **Disable unnecessary services** in Windows VMs
3. **Install antivirus** in base images if working with malware
4. **Regular snapshots** before risky operations
5. **Network segmentation** for different test scenarios

### Isolation Best Practices
- Use separate VMs for different security domains
- Don't mix production credentials with test VMs
- Clear browser data and temp files before VM disposal
- Use separate networks for internet access vs internal testing

## 🔍 Security Monitoring

### Access Logging
Monitor libvirt access:
```bash
# Monitor VM creation/destruction
sudo journalctl -u libvirtd -f

# Monitor disk usage
watch -n 5 'du -sh /var/lib/libvirt/images/*'
```

### Network Monitoring
Monitor VM network activity:
```bash
# Install network monitoring
sudo apt install nmap tcpdump wireshark-common

# Monitor libvirt bridge
sudo tcpdump -i virbr0
```

## 🚨 Incident Response

### VM Compromise
If a VM is compromised:
1. **Isolate immediately**: `virsh destroy <vm_name>`
2. **Preserve evidence**: Don't delete disk, move to quarantine
3. **Document**: Note IP addresses, files accessed, timeline
4. **Clean up**: Remove VM after investigation
5. **Review**: Check base image and other VMs

### Data Exfiltration Prevention
- Block internet access to sensitive VMs when not needed
- Monitor data transfers from VMs
- Use dedicated networks for high-security testing
- Implement logging on all file transfers

## 📋 Security Checklist

### Before Running Scripts
- [ ] User accounts reviewed and minimized
- [ ] Firewall configured and enabled
- [ ] System updated with latest security patches
- [ ] Antivirus installed on host (if analyzing malware)
- [ ] Network isolation configured for test scenarios
- [ ] Backup strategy in place for important data

### After VM Creation
- [ ] VM network properly isolated
- [ ] Strong local passwords set
- [ ] Windows Defender/firewall configured
- [ ] Unnecessary services disabled
- [ ] Updates applied to base image
- [ ] Snapshot created before modifications

### Before VM Disposal
- [ ] Important data backed up
- [ ] Browser data cleared
- [ ] Temporary files deleted
- [ ] Credentials rotated/changed
- [ ] Logs reviewed for suspicious activity

## 🔧 Secure Configuration Examples

### Isolated Network Setup
```bash
# Create isolated network for malware analysis
sudo virsh net-create-from-file malware-network.xml

# malware-network.xml content:
<network>
  <name>malware-isolated</name>
  <bridge name='virmalbr'/>
  <forward mode='nat'>
    <nat>
      <port start='1024' end='65535'/>
    </nat>
  </forward>
  <ip address='192.168.200.1' netmask='255.255.255.0'>
    <dhcp>
      <range start='192.168.200.100' end='192.168.200.200'/>
    </dhcp>
  </ip>
</network>
```

### Secure libvirt Configuration
```bash
# Edit /etc/libvirt/libvirtd.conf
auth_unix_ro = "polkit"
auth_unix_rw = "polkit"
unix_sock_group = "libvirt"
unix_sock_dir = "/var/run/libvirt"

# Restart libvirt
sudo systemctl restart libvirtd
```

## 🚨 Emergency Procedures

### Immediate VM Isolation
```bash
# Stop all VMs quickly
for vm in $(virsh list --name); do
    sudo virsh destroy "$vm"
done

# Disconnect all networks
sudo virsh net-destroy default
```

### Complete Cleanup
```bash
# Remove all Windows Home Lab VMs
./scripts/utilities/cleanup-vms.sh --all --yes

# Clean disks
sudo rm -rf /var/lib/libvirt/images/Win*
```

---

⚠️ **Always review security implications** before testing potentially malicious software in these VMs. These VMs provide isolation but are not completely infallible.

📞 **Report security issues**: Create GitHub issues with "SECURITY" label for immediate attention.