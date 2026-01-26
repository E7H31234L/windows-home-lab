# Security Guide

## 🔒 Security Overview

This guide covers security considerations for operating the Windows Home Lab environment. The project creates disposable Windows VMs for testing and development purposes.

## 🚨 Critical Security Considerations

### Privilege Management
- **Never run scripts as root directly** - always as regular user with sudo
- Scripts validate sudo access automatically
- All operations require elevated privileges for libvirt management
- User must be in `kvm` and `libvirt` groups

### Network Isolation
- VMs use default NAT network by default
- Consider creating isolated networks for sensitive testing
- Never bridge VMs to production networks without security review
- Use firewall rules to restrict VM network access

### Base Image Security
- Base images are set read-only after creation
- Never boot directly from base images (use child VMs)
- Regularly update base images with security patches
- Verify ISO integrity before base image creation

### Data Protection
- All sensitive data in VMs is disposable by design
- Move important data to host before VM destruction
- Consider encrypted storage for sensitive test data
- Securely wipe VM disks before deletion if needed

## 🛡️ Security Features

### Script Security
- **Input Validation**: All user inputs are validated and sanitized
- **Path Security**: File paths are validated to prevent directory traversal
- **Command Injection Prevention**: Parameters are properly quoted and escaped
- **Error Handling**: Scripts fail safely instead of continuing with errors

### System Security
- **Permission Validation**: Scripts verify user group membership
- **Service Security**: libvirt daemon runs with minimal privileges
- **Audit Logging**: Operations are logged for security monitoring
- **Resource Limits**: VM resource usage is controlled

## 🔐 Security Hardening Checklist

### Host System Hardening
- [ ] Regular system updates: `sudo apt update && sudo apt upgrade`
- [ ] Enable firewall: `sudo ufw enable`
- [ ] Configure SSH keys (disable password auth)
- [ ] Enable automatic security updates
- [ ] Monitor system logs for suspicious activity

### libvirt Security
- [ ] Restrict libvirt access to authorized users only
- [ ] Use TLS for libvirt remote connections
- [ ] Enable libvirt audit logging
- [ ] Configure AppArmor/SELinux for libvirt
- [ ] Regular security scans of libvirt configuration

### VM Security
- [ ] Use isolated networks for sensitive testing
- [ ] Disable unnecessary VM services
- [ ] Install antivirus software in VMs
- [ ] Regular VM patching and updates
- [ ] Secure VM configuration templates

### Network Security
- [ ] Implement network segmentation
- [ ] Use firewall rules to restrict VM traffic
- [ ] Monitor network traffic for anomalies
- [ ] Configure VPN access if remote management needed
- [ ] Regular network security assessments

## 🚨 Incident Response

### Security Incident Types

#### 1. Compromised VM
**Symptoms**: Unusual network traffic, suspicious processes, data exfiltration

**Response**:
1. **Isolate**: `virsh suspend <vm_name>`
2. **Preserve**: `virsh dumpxml <vm_name> > evidence.xml`
3. **Analyze**: Review logs and memory dumps
4. **Contain**: Disconnect from network
5. **Eradicate**: `virsh undefine --remove-all-storage <vm_name>`

#### 2. Host System Compromise
**Symptoms**: Rootkits, system modifications, unauthorized access

**Response**:
1. **Disconnect**: Remove from network immediately
2. **Preserve**: Create disk image for forensics
3. **Assess**: Determine scope and impact
4. **Rebuild**: Reinstall system from trusted media
5. **Review**: Audit all VMs and configurations

#### 3. Data Breach
**Symptoms**: Unauthorized data access, data exfiltration

**Response**:
1. **Identify**: Determine what data was compromised
2. **Contain**: Stop further data loss
3. **Notify**: Report according to policy/regulations
4. **Investigate**: Analyze breach vector
5. **Remediate**: Fix vulnerabilities and improve controls

### Evidence Collection

#### VM Evidence
```bash
# VM state
virsh dumpxml <vm_name> > vm-config.xml

# Memory dump (if VM is running)
virsh dump <vm_name> --memory-only --file memory.dump

# Disk image (copy for analysis)
sudo cp /var/lib/libvirt/images/<vm_disk>.qcow2 evidence-disk.qcow2
```

#### System Evidence
```bash
# System logs
sudo journalctl --since "2 hours ago" > system.log

# Network connections
sudo netstat -tulpn > network.log

# Running processes
ps aux > processes.log

# libvirt logs
sudo journalctl -u libvirtd -b > libvirt.log
```

## 🔍 Security Monitoring

### Log Monitoring
Monitor these log sources regularly:
- System logs: `sudo journalctl -f`
- libvirt logs: `sudo journalctl -u libvirtd -f`
- Authentication logs: `sudo journalctl -u sshd -f`
- Firewall logs: `sudo ufw status verbose`

### Network Monitoring
```bash
# Monitor libvirt network traffic
sudo tcpdump -i virbr0

# Check active connections
sudo netstat -tulpn | grep :LIBVIRT

# Monitor VM network usage
virsh domiflist <vm_name>
```

### VM Activity Monitoring
```bash
# VM resource usage
virsh domstats <vm_name>

# VM console access
virsh console <vm_name>

# VM block device statistics
virsh domblkstat <vm_name>
```

## 🛠️ Security Tools Integration

### Security Scanning
```bash
# Check script security
shellcheck scripts/*.sh

# Scan for vulnerabilities
sudo apt install lynis
sudo lynis audit system

# Check file permissions
find /var/lib/libvirt/ -type f -perm /o+w
```

### Intrusion Detection
Consider installing:
- **AIDE**: File integrity monitoring
- **OSSEC**: Host-based intrusion detection
- **Fail2ban**: Brute force protection
- **Rkhunter**: Rootkit detection

## 📋 Security Best Practices

### Daily
- [ ] Review system and libvirt logs
- [ ] Check for unusual VM activity
- [ ] Verify security patches are applied
- [ ] Monitor disk space and resource usage

### Weekly
- [ ] Review VM inventory and usage
- [ ] Update base images with security patches
- [ ] Audit user access and permissions
- [ ] Check network traffic patterns

### Monthly
- [ ] Security assessment of base images
- [ ] Review and update security policies
- [ ] Test incident response procedures
- [ ] Backup critical configurations

## 🔒 Recommended Security Policies

### Access Control
- Only authorized users may create/destroy VMs
- VM access logs must be retained for 90 days
- Remote access requires VPN and MFA
- Privileged accounts must use SSH keys

### Data Classification
- **Public**: General VM configurations
- **Internal**: VM names, resource allocations
- **Confidential**: Test data, credentials in VMs
- **Restricted**: Production data, sensitive research

### Acceptable Use
- VMs may only be used for authorized testing
- Illegal activities are strictly prohibited
- Data exfiltration is monitored and blocked
- All security incidents must be reported

---

## 🚨 Emergency Contacts

For security incidents:
1. **Immediate Response**: Isolate affected systems
2. **Documentation**: Preserve all evidence
3. **Reporting**: Follow organizational incident response process
4. **Recovery**: Rebuild from trusted sources

---

Remember: Security is an ongoing process, not a one-time setup. Regular monitoring, updates, and assessments are essential for maintaining a secure home lab environment.