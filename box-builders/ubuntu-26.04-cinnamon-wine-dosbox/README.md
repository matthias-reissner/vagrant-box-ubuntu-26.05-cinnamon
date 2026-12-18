# Ubuntu 26.04 Cinnamon + Wine + DOSBox Vagrant Box

This is a separate builder based on the `ubuntu-26.04-cinnamon` builder. It
keeps that box unchanged and creates a Cinnamon desktop box with Chromium,
xrdp, and Wine. The requested directory and box name use the spelling
`ubuntu-26.04-cinnamon-wine-dosbox`.

The source files were copied without Packer caches, temporary build state, or
the existing `.box` artifact. The build reuses the sibling Cinnamon builder's
ISO cache when available; otherwise Packer downloads the Ubuntu Server ISO.
Later builds use the available local Packer cache.

## Included software

- Ubuntu 26.04.1 LTS Server with `cinnamon-core`, LightDM, and the graphical
  boot target.
- Chromium and `chromium-ffmpeg` from the Snap Store. The official Chromium
  snap does not expose the codec snap's content plug, so it remains
  unconnected.
- DOSBox from Ubuntu's package repositories.
- xrdp, xrdp-sesman, and xorgxrdp, enabled at boot on TCP port 3389.
- Wine from Ubuntu's repositories: `wine`, `wine64`, `fonts-wine`, and
  `winetricks`.
- SSH, the `vagrant` user, and VirtualBox Guest Additions.

### 32- und 64-Bit-Apps parallel mit Multiarch

Wine is installed for 64-bit Windows applications. To keep the default image
smaller, the 32-bit i386 Wine runtime is not installed. For parallel 32-bit and
64-bit Wine applications on Debian, Ubuntu, or Linux Mint, enable Multiarch
and install the additional packages inside the guest:

```bash
sudo dpkg --add-architecture i386
sudo apt update
sudo apt install wine wine64 wine32 libwine libwine:i386 fonts-wine winetricks
```

Neuere WineHQ-Pakete ab Wine 9/10 verwenden oft bereits den WoW64-Modus, mit
dem 32-Bit-Apps auch in 64-Bit-Präfixen laufen können. Für maximale
Kompatibilität mit älterer Software sind getrennte Präfixe jedoch weiterhin
der zuverlässige Weg.

Lege für 32-Bit- und 64-Bit-Programme jeweils eigene Präfixe an. Die
Verzeichnisse dürfen vor dem ersten Aufruf von `wineboot` noch nicht existieren:

```bash
# 32-Bit-Präfix erstellen
WINEPREFIX="$HOME/.wine32" WINEARCH=win32 wineboot

# 64-Bit-Präfix erstellen
WINEPREFIX="$HOME/.wine64" WINEARCH=win64 wineboot
```

Starte Programme mit dem jeweils passenden Präfix:

```bash
# 32-Bit-App
WINEPREFIX="$HOME/.wine32" wine /pfad/zur/app32.exe

# 64-Bit-App
WINEPREFIX="$HOME/.wine64" wine /pfad/zur/app64.exe
```

Für kürzere Befehle kannst du diese Aliase in `~/.bashrc` eintragen:

```bash
alias wine32='WINEPREFIX="$HOME/.wine32" WINEARCH=win32 wine'
alias wine64='WINEPREFIX="$HOME/.wine64" WINEARCH=win64 wine'
```

Danach die Konfiguration laden und Programme direkt starten:

```bash
source ~/.bashrc
wine32 app.exe
wine64 app.exe
```

Für eine grafische Verwaltung der getrennten Präfixe eignet sich alternativ
Bottles über Flatpak.

Wine Mono and Wine Gecko are not preloaded. Wine can offer to download them
when an application needs .NET or embedded HTML support. `winetricks` is
available to add application-specific runtimes on demand; those downloads
should not be cached in the base image.

## Keeping the image small

- Apt installs use `--no-install-recommends`.
- The optional 32-bit Wine runtime and unrelated development tools are omitted.
- Wine prefixes and application-specific runtimes are created only when needed.
- Build-only compiler, DKMS, kernel-header, and Perl packages used for VirtualBox
  Guest Additions are purged after module installation.
- Apt and Snap download caches and temporary build files are removed before
  packaging.

Wine is a user application, not a boot service; it does not add a background
daemon to slow startup.

DOSBox is installed for legacy DOS applications and games. Start it with
`dosbox`; mount a host-shared or guest directory from the DOSBox prompt when
you need to access files.

## Build

Requirements: Windows 10/11 (64-bit), VirtualBox, Vagrant, Packer, Windows
OpenSSH Client (`ssh-keygen`), and internet access.

From this directory, run:

```powershell
.\create-box.bat
```

The script initializes Packer, checks formatting and configuration, builds
`output\ubuntu-26.04-cinnamon-wine-dosbox.box`, and registers it locally as
`ubuntu-26.04-cinnamon-wine-dosbox`.

The Packer build VM uses 2 CPUs, 2 GiB RAM, and a dynamic 20 GB disk. A temporary
Ed25519 SSH key is created for the build and removed afterward. SSH password
authentication is disabled. Stop any running VM that uses this box before
replacing its registered image; VirtualBox may keep the existing box disk
locked.

## Test and connect

The included `Vagrantfile` starts a local test VM with 2 CPUs and 4 GiB RAM.
Use:

```powershell
vagrant up --provider virtualbox
vagrant ssh
vagrant halt
```

RDP is forwarded from host `127.0.0.1:3389` to guest TCP port 3389. Connect to
`localhost:3389`. This localhost-only binding avoids exposing the default
`vagrant`/`vagrant` desktop password to the network. Change the guest password
before enabling LAN access, then bind the forwarded port to an appropriate
host interface and allow the selected port in the host firewall.

SSH uses the Vagrant key; SSH password authentication is disabled. The default
desktop password is `vagrant`; change it before using the VM beyond local
testing.

## Use in another project

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "ubuntu-26.04-cinnamon-wine-dosbox"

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

To register the generated box manually:

```powershell
vagrant box add --name ubuntu-26.04-cinnamon-wine-dosbox .\output\ubuntu-26.04-cinnamon-wine-dosbox.box
```

## Build status

The DOSBox-enabled box is registered locally as
`ubuntu-26.04-cinnamon-wine-dosbox` (VirtualBox, version `0`). The final
`.box` artifact is 3,166,779,996 bytes (about 2.95 GiB).

A clean smoke test booted the registered box and verified the renamed guest
hostname, Wine 10.0, `winetricks`, DOSBox 0.74-3, Chromium and
`chromium-ffmpeg`, plus xrdp enabled and active on TCP port 3389. The temporary
test VM was destroyed after testing.
