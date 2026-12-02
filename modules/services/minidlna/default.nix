{ config, pkgs, ... }:
let
  cfg = config.services.minidlna;
in
{
  homelab.monitoring.units = [ "minidlna.service" ];

  services.minidlna = {
    enable = true;
    openFirewall = true;
    settings = {
      friendly_name = "Programs";
      media_dir = [ "/mnt/programs" ];
    };
  };

  systemd.services.minidlna-rescan = {
    startAt = "*:0/2";
    path = [
      pkgs.coreutils
      pkgs.findutils
      pkgs.systemd
    ];
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "minidlna-rescan";
    };
    script = ''
      set -o pipefail
      state=/var/lib/minidlna-rescan
      listing=$(find ${toString cfg.settings.media_dir} -printf '%P %s %T@\n' | sort | sha256sum)
      previous=$(cat "$state/seen" 2>/dev/null || true)
      indexed=$(cat "$state/indexed" 2>/dev/null || true)
      echo "$listing" > "$state/seen"
      if [ "$listing" != "$previous" ] || [ "$listing" = "$indexed" ]; then
        exit 0
      fi
      systemctl stop minidlna
      rm -f ${cfg.settings.db_dir}/files.db
      systemctl start minidlna
      echo "$listing" > "$state/indexed"
    '';
  };
}
