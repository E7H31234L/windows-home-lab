#!/usr/bin/env pwsh
# Windows Home Lab Setup Script for Windows Hosts

# Set strict error handling
Set-StrictMode -Version Latest

# Import WinLab modules
$scriptPath = Split-Path -Parent $MyInvocation.MyCommand.Path
. "$scriptPath\..\scripts\windows\WinLabCore.psm1"

# Display welcome message
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "    Windows Home Lab - Windows Host Setup" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "This script sets up Windows Home Lab on your Windows machine" -ForegroundColor White
Write-Host "using PowerShell and Hyper-V virtualization." -ForegroundColor White
Write-Host ""

# Test PowerShell environment
Test-PowerShellEnvironment

# Install prerequisites
Write-Host "🔧 Installing Prerequisites..." -ForegroundColor Yellow
Install-WindowsLabDependencies

# Enable Windows features
Write-Host "🖥 Enabling Windows Features..." -ForegroundColor Yellow
Enable-WindowsFeatures

# Validate installation
Write-Host "✅ Validating Installation..." -ForegroundColor Green
Test-WindowsLabInstallation

# Configure user environment
Write-Host "⚙️  Configuring Environment..." -ForegroundColor Yellow
Set-WindowsLabEnvironment

# Show completion message
Write-Host ""
Write-Host "================================================" -ForegroundColor Green
Write-Host "✅ Windows Home Lab setup completed successfully!" -ForegroundColor Green
Write-Host "================================================" -ForegroundColor Green
Write-Host ""
Write-Host "📚 Quick Start Guide:" -ForegroundColor Cyan
Write-Host "1. Open PowerShell and run: Import-Module WinLabCore" -ForegroundColor White
Write-Host "2. Create VM: New-WinLabVM -Name 'MyFirstVM' -Memory 8 -VCPU 4" -ForegroundColor White
Write-Host "3. List VMs: Get-WinLabVMList" -ForegroundColor White
Write-Host ""
Write-Host "📖 Documentation available at: https://github.com/E7H31234L/Windows-Home-Lab" -ForegroundColor Cyan
Write-Host ""