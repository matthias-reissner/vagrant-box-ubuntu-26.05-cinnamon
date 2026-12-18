#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get -o DPkg::Lock::Timeout=1800 update
apt-get -o DPkg::Lock::Timeout=1800 install -y --no-install-recommends \
  cinnamon-core \
  build-essential \
  dkms \
  lightdm \
  lightdm-gtk-greeter \
  "linux-headers-$(uname -r)" \
  perl \
  snapd \
  dosbox-x \
  wine \
  wine64 \
  fonts-wine \
  winetricks \
  xserver-xorg-core \
  xrdp \
  xorgxrdp

if systemctl is-active --quiet lightdm.service; then
  systemctl stop lightdm.service
fi

mkdir -p /mnt/vbox
mount -o loop /home/vagrant/VBoxGuestAdditions.iso /mnt/vbox
set +e
sh /mnt/vbox/VBoxLinuxAdditions.run --nox11
additions_status=$?
set -e
if [ "$additions_status" -ne 0 ]; then
  if [ "$additions_status" -ne 2 ] ||
    ! modinfo -F filename vboxguest >/dev/null 2>&1 ||
    ! modinfo -F filename vboxsf >/dev/null 2>&1; then
    echo "VirtualBox Guest Additions failed with exit status $additions_status." >&2
    exit "$additions_status"
  fi
  echo "Guest Additions returned 2, but the required guest and shared-folder modules are installed."
fi
umount /mnt/vbox

snap install chromium
snap install chromium-ffmpeg
chromium_connections="$(snap connections chromium)"
if grep -Fq 'chromium:chromium-ffmpeg' <<< "$chromium_connections"; then
  snap connect chromium:chromium-ffmpeg chromium-ffmpeg:chromium-ffmpeg
else
  echo "Chromium does not expose the chromium-ffmpeg content plug; the codec snap is installed but not attached."
fi

install -d -m 0700 -o vagrant -g vagrant /home/vagrant/.ssh
install -m 0600 -o vagrant -g vagrant \
  /tmp/vagrant-insecure.pub /home/vagrant/.ssh/authorized_keys
rm -f /tmp/vagrant-insecure.pub
rm -rf /mnt/vbox /home/vagrant/VBoxGuestAdditions.iso

cat > /home/vagrant/.xsessionrc <<'EOF'
export XAUTHORITY="$HOME/.Xauthority"
EOF
chown vagrant:vagrant /home/vagrant/.xsessionrc
chmod 0644 /home/vagrant/.xsessionrc

printf '%s\n' 'vagrant ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/90-vagrant
chmod 0440 /etc/sudoers.d/90-vagrant
visudo -cf /etc/sudoers.d/90-vagrant

cat > /etc/ssh/sshd_config.d/00-vagrant.conf <<'EOF'
PasswordAuthentication no
PermitRootLogin no
EOF
sshd -t

systemctl enable lightdm.service
systemctl enable xrdp.service xrdp-sesman.service
systemctl set-default graphical.target

apt-get -o DPkg::Lock::Timeout=1800 purge -y \
  build-essential \
  dkms \
  "linux-headers-$(uname -r)" \
  perl
apt-get -o DPkg::Lock::Timeout=1800 autoremove --purge -y
apt-get clean
rm -rf /var/lib/apt/lists/* /var/tmp/*
rm -rf /var/lib/snapd/cache/*
find /var/log -type f -exec truncate -s 0 {} \;
rm -f /var/log/*.gz /var/log/*.[0-9]
rm -f /etc/ssh/ssh_host_*
cloud-init clean --logs --seed
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
rm -f /home/vagrant/.bash_history

install -d -m 0755 /etc/systemd/network
cat > /etc/systemd/network/10-vagrant.network <<'EOF'
[Match]
Name=enp0s3

[Network]
DHCP=yes
EOF
chmod 0644 /etc/systemd/network/10-vagrant.network
networkctl reload
networkctl reconfigure enp0s3

cat > /etc/systemd/system/vagrant-ssh-hostkeys.service <<'EOF'
[Unit]
Description=Generate SSH host keys before the SSH socket starts
DefaultDependencies=no
After=local-fs.target
Before=ssh.socket sockets.target
ConditionPathExistsGlob=!/etc/ssh/ssh_host_*_key

[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A

[Install]
WantedBy=sockets.target
EOF
systemctl enable vagrant-ssh-hostkeys.service
sync
fstrim -av || true
