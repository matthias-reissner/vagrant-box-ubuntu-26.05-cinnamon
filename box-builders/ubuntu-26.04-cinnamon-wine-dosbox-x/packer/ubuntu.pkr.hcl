packer {
  required_plugins {
    virtualbox = {
      source  = "github.com/hashicorp/virtualbox"
      version = ">= 1.1.3, < 2.0.0"
    }
    vagrant = {
      source  = "github.com/hashicorp/vagrant"
      version = ">= 1.1.0, < 2.0.0"
    }
  }
}

variable "packer_ssh_private_key_file" {
  type        = string
  description = "Path to the temporary SSH key used during the build"
}

source "virtualbox-iso" "ubuntu-2604" {
  vm_name          = "ubuntu-26.04-cinnamon-wine-dosbox-x"
  guest_os_type    = "Ubuntu_64"
  iso_url          = "https://releases.ubuntu.com/26.04/ubuntu-26.04.1-live-server-amd64.iso"
  iso_checksum     = "sha256:cc8a95cde20f6ced61a322420de00f10cc3c90ced545daa46cb9c1a117f1d927"
  http_directory   = "${path.root}/http"
  output_directory = "${path.root}/../output-virtualbox"

  headless               = true
  boot_wait              = "5s"
  boot_keygroup_interval = "100ms"
  boot_command = [
    "<esc><wait>",
    "c<wait>",
    "linux /casper/vmlinuz autoinstall ds=nocloud-net\\;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ ---<enter>",
    "initrd /casper/initrd<enter>",
    "boot<enter>"
  ]

  ssh_username         = "vagrant"
  ssh_private_key_file = var.packer_ssh_private_key_file
  ssh_timeout          = "90m"
  shutdown_command     = "sudo shutdown -P now"
  guest_additions_mode = "upload"
  guest_additions_path = "VBoxGuestAdditions.iso"

  cpus                     = 2
  memory                   = 2048
  disk_size                = 20480
  hard_drive_interface     = "sata"
  hard_drive_nonrotational = true
  hard_drive_discard       = true

  vboxmanage = [
    ["modifyvm", "{{.Name}}", "--graphicscontroller", "vmsvga"],
    ["modifyvm", "{{.Name}}", "--audio-enabled", "off"]
  ]
}

build {
  sources = ["source.virtualbox-iso.ubuntu-2604"]

  provisioner "file" {
    source      = "${path.root}/files/vagrant-insecure.pub"
    destination = "/tmp/vagrant-insecure.pub"
  }

  provisioner "shell" {
    script          = "${path.root}/scripts/provision.sh"
    execute_command = "sudo -n bash '{{ .Path }}'"
  }

  post-processors {
    post-processor "vagrant" {
      provider_override = "virtualbox"
      compression_level = 6
      output            = "${path.root}/../output/ubuntu-26.04-cinnamon-wine-dosbox-x.box"
    }
  }
}
