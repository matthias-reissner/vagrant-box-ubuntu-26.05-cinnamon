# Ubuntu 26.04 Cinnamon Vagrant Box (VirtualBox)

This builder creates a Vagrant box from the official Ubuntu 26.04.1 LTS Server
ISO. It does not use a third-party Ubuntu box as its base. The image includes
the `cinnamon-core` desktop, Chromium, and the `chromium-ffmpeg` codec snap,
along with xrdp, SSH, the `vagrant` user, and VirtualBox Guest Additions.

The builder is located at `box-builders\ubuntu-26.04-cinnamon` in the
`vagrant-box-ubuntu-26.05-cinnamon` project.

## Installed desktop and browser

- `cinnamon-core` from Ubuntu packages, installed without recommended extras.
- Chromium and `chromium-ffmpeg` from the Snap Store.
- LightDM with the GTK greeter, and the graphical boot target.
- xrdp and sesman enabled at boot, with the Xorg backend installed; xrdp listens
  on TCP port 3389.
- The XRDP Cinnamon session exports its Xauthority file so confined Snap GUI
  apps such as Chromium can connect to the remote X display.
- The local VirtualBox test configuration forwards host TCP port 3389 to the VM
  on localhost only. If the host port is occupied, Vagrant may select another.

Build-only compiler, DKMS, kernel-header, and Perl packages used for VirtualBox
Guest Additions are purged after the modules are built. Apt and Snap download
caches are cleaned before packaging to keep the box lean.

## Current build status

The rebuilt box is registered locally as `ubuntu-26.04-cinnamon` version
`1.0.0`. A fresh VM booted successfully; xrdp and sesman are active, Chromium
and its codec snap are installed, and `/home/vagrant/.xsessionrc` contains the
Xauthority setting needed by Chromium in an XRDP session. The fresh VM's
interactive RDP login has not yet been tested. The official Chromium snap does
not expose the `chromium-ffmpeg` content plug, so that snap is installed but
cannot be connected to Chromium.

## Requirements

- Windows 10/11 (64-bit)
- Oracle VirtualBox
- Vagrant
- Packer
- Windows OpenSSH Client (`ssh-keygen`)
- Internet access for the Ubuntu ISO, Packer plugins, and Ubuntu packages

## Build and test the box

Run `create-box.bat` from this directory. It checks the required tools, runs
Packer init, formatting and validation, builds
`output\ubuntu-26.04-cinnamon.box`, and registers it locally as
`ubuntu-26.04-cinnamon`.

The PowerShell commands to rebuild and force-register the box are:

```powershell
Set-Location 'C:\Users\Matthias\Desktop\matthias-reissner\vagrant-box-ubuntu-26.05-cinnamon\box-builders\ubuntu-26.04-cinnamon'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\build-box.ps1'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& 'C:\Program Files\Vagrant\bin\vagrant.exe' box add --force --name ubuntu-26.04-cinnamon '.\output\ubuntu-26.04-cinnamon.box'
```

Stop VMs using the existing box before replacing it: VirtualBox can keep the
registered VMDK locked while a VM is running. For this rebuild, the new box was
added as version `1.0.0` instead, leaving the active VM untouched.

The first build downloads the Ubuntu Server ISO and may take longer while
Ubuntu installs security updates. Subsequent builds use the local Packer cache.
The build VM uses 2 CPUs, 2 GiB RAM, and a dynamic 20 GB disk. A temporary
Ed25519 SSH key is created for the build and removed afterward. SSH password
authentication is disabled.

The local `Vagrantfile` can be used to test the resulting box:

```powershell
vagrant up --provider virtualbox
vagrant ssh
vagrant halt
```

The test VM uses 2 CPUs and 4 GiB RAM.
Log in at the desktop as `vagrant` with password `vagrant`.
For RDP, connect to `localhost:3389` (or the host port Vagrant reports if
3389 is occupied). The forwarding binds to localhost to avoid exposing the
default `vagrant`/`vagrant` credentials to the network. For LAN access, bind
the forwarded port to an appropriate host interface, change the guest password
first, and allow the selected host TCP port through the host firewall.

## Use the box in another project

After building, use the registered box name in another project's `Vagrantfile`:

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "ubuntu-26.04-cinnamon"

  config.vm.provider "virtualbox" do |vb|
    vb.cpus = 2
    vb.memory = 4096
  end

  config.vm.network "forwarded_port",
    guest: 3389,
    host: 3389,
    id: "rdp",
    protocol: "tcp",
    host_ip: "127.0.0.1",
    auto_correct: true
end
```

Connect to `localhost:3389` for RDP. This localhost-only forwarding is
intentional because the image uses the default `vagrant`/`vagrant` password.
For LAN access, change that password, bind the forwarded port to a suitable
host interface instead of `127.0.0.1`, and allow the selected TCP port through
the host firewall.

To register the generated box on another machine:

```powershell
vagrant box add --name ubuntu-26.04-cinnamon .\output\ubuntu-26.04-cinnamon.box
```
