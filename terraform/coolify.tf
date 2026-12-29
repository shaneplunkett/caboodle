resource "incus_instance" "coolify" {
  name     = "coolify"
  remote   = "pve"
  type     = "virtual-machine"
  image    = "images:debian/13/cloud"
  profiles = []

  device {
    name = "eth0"
    type = "nic"
    properties = {
      nictype = "bridged"
      parent  = "br0"
      hwaddr  = unifi_client.device["coolify"].mac
    }
  }

  device {
    name = "root"
    type = "disk"
    properties = {
      path = "/"
      pool = "default"
      size = "100GiB"
    }
  }

  config = {
    "boot.autostart"     = "true"
    "limits.cpu"         = "4"
    "limits.memory"      = "8GiB"
    "snapshots.schedule" = "@daily"
    "snapshots.expiry"   = "3d"
    "cloud-init.user-data" = "#cloud-config\n${yamlencode({
      hostname       = "coolify"
      disable_root   = false
      ssh_pwauth     = false
      package_update = true
      packages       = ["curl", "ca-certificates", "nftables", "openssh-server", "unattended-upgrades"]
      write_files = [
        {
          path    = "/etc/nftables.conf"
          defer   = true
          content = <<-NFT
            table inet coolify {
              chain incoming {
                type filter hook prerouting priority -150; policy drop;
                iifname "lo" accept
                iifname "docker*" accept
                iifname "br-*" accept
                ct state established,related accept
                udp sport 67 udp dport 68 accept
                meta l4proto ipv6-icmp accept
                ip saddr ${local.lan_addresses.ingress} tcp dport { 80, 8000, 6001, 6002 } accept
              }
            }
          NFT
        },
        {
          path    = "/etc/systemd/system/docker.service.d/firewall.conf"
          content = <<-UNIT
            [Unit]
            Requires=nftables.service
            After=nftables.service
          UNIT
        },
        {
          path        = "/usr/local/sbin/bootstrap-coolify"
          permissions = "0700"
          content     = <<-SCRIPT
            #!/bin/sh
            set -eu
            systemctl daemon-reload
            systemctl enable nftables.service
            if ! nft list chain inet coolify incoming >/dev/null 2>&1; then
              systemctl restart nftables.service
            fi
            nft list chain inet coolify incoming >/dev/null
            systemctl enable --now ssh.service
            export USER=root HOME=/root
            cd /root
            curl --retry 3 -fsSL https://raw.githubusercontent.com/coollabsio/coolify/v4.7.13/scripts/install.sh -o install.sh
            echo 'e882a112d2273794fc25672737ccc1ee8a52079e6a864b503593ca7214324b3a  install.sh' | sha256sum -c -
            install -m 0600 /dev/null /root/coolify-install.log
            bash install.sh 4.7.13 > /root/coolify-install.log 2>&1
            curl --retry 30 --retry-all-errors --retry-delay 5 -fsS http://127.0.0.1:8000/api/health >/dev/null
          SCRIPT
        }
      ]
      runcmd = [["/usr/local/sbin/bootstrap-coolify"]]
    })}"
  }

  wait_for {
    type = "cloud-init"
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [image, config["cloud-init.user-data"]]
  }
}
