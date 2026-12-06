{ config, lib, ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";

  virtualisation.podman.autoPrune = {
    enable = true;
    dates = "daily";
    flags = [ "--all" ];
  };

  programs.nh.clean = {
    dates = "daily";
    extraArgs = "--keep 1";
  };

  systemd.services.clean-after-deploy =
    let
      systemctl = "${config.systemd.package}/bin/systemctl";
      containers = map (name: "podman-${name}.service") (
        builtins.attrNames config.virtualisation.oci-containers.containers
      );
    in
    {
      description = "Drop the last deploy's generation and images";
      wantedBy = [ "multi-user.target" ];
      after = containers;
      restartTriggers = [ config.system.configurationRevision ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStartPre = lib.optional (
          containers != [ ]
        ) "${systemctl} start ${lib.concatStringsSep " " containers}";
        ExecStart =
          lib.optional config.programs.nh.clean.enable "${systemctl} start --no-block nh-clean.service"
          ++ lib.optional config.virtualisation.podman.enable "${systemctl} start --no-block podman-prune.service";
      };
    };

  users.users.root.openssh.authorizedKeys.keys =
  [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINfq31bP+xQwlO/joZeGU6LaLYZXV2ql7TLSv5ToVUtJ"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILdTY8wgvOF7hBkxKBJa8SwjtfsL8BEDZA2xOFZaLsLj shane@code"
  ]
  ++ lib.optional config.homelab.deployedByRunner "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEwMm4iT56bQb/ujy15aoiHBZueU5FexFQNusMCq7BFD runner-deploy";

  system.stateVersion = "26.11";
}
