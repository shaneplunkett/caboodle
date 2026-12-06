{ config, lib, ... }:
let
  port = 3773;
  user = "shane";
  tailscale = lib.getExe config.services.tailscale.package;
in
{
  users.users.${user}.linger = true;

  home-manager.users.${user} =
    { config, lib, ... }:
    {
      programs.t3code.server = {
        enable = true;
        extraArgs = [
          "--mode"
          "web"
          "--host"
          "127.0.0.1"
          "--port"
          (toString port)
          "--base-dir"
          "${config.home.homeDirectory}/.t3"
        ];
      };

      systemd.user.services.t3code.Service = {
        Environment = [
          "PATH=${
            lib.concatStringsSep ":" [
              "${config.home.profileDirectory}/bin"
              "/run/wrappers/bin"
              "/run/current-system/sw/bin"
              "/nix/var/nix/profiles/default/bin"
            ]
          }"
          "SHELL=${lib.getExe config.programs.fish.package}"
        ];
        Restart = lib.mkForce "always";
        KillMode = "mixed";
        OOMPolicy = "continue";
      };
    };

  systemd.services.vex-code-serve = {
    description = "Serve vex-code to the tailnet over HTTPS";
    after = [ "tailscaled-autoconnect.service" ];
    wants = [ "tailscaled-autoconnect.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${tailscale} serve --bg --https=443 http://127.0.0.1:${toString port}";
    };
  };
}
