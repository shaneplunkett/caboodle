{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = 3773;
  user = "shane";
  inherit (config.users.users.${user}) home group;
  tailscale = lib.getExe config.services.tailscale.package;
  userdata = "${home}/.t3/userdata";
  databases = [
    "statev2"
    "todos"
  ];
  dumps = "/var/backup/vex-code";
in
{
  users.users.${user}.linger = true;

  homelab.backup = {
    paths = [
      dumps
      "${home}/.t3"
      "${home}/.claude"
      "${home}/.claude-work"
      "${home}/.codex"
      "${home}/.codex-bare"
      "${home}/.codex-code"
    ];
    exclude = map (name: "${userdata}/${name}.sqlite*") databases ++ [
      "${userdata}/state.sqlite*"
      "${userdata}/browser-artifacts"
      "${userdata}/caches"
      "${userdata}/logs"
      "${home}/.t3/caches"
      "${home}/.t3/dev"
      "${home}/.t3/tools"
      "${home}/.t3/worktrees"
    ];
    prepare = ''
      install -d -m 0700 -o ${user} -g ${group} ${dumps}
      for name in ${lib.concatStringsSep " " databases}; do
        if [ -e ${userdata}/$name.sqlite ]; then
          rm -f ${dumps}/$name.sqlite
          ${lib.getExe' pkgs.util-linux "runuser"} -u ${user} -- \
            ${lib.getExe' pkgs.sqlite "sqlite3"} ${userdata}/$name.sqlite "VACUUM INTO '${dumps}/$name.sqlite'"
        fi
      done
    '';
  };

  home-manager.users.${user} =
    { config, lib, ... }:
    {
      home.packages = [ pkgs.mcp-grafana ];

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
