{ lib, pkgs, ... }:
let
  startAgent = pkgs.writeShellScriptBin "rbw-agent" ''
    exec ${lib.getExe' pkgs.systemd "systemctl"} --user start rbw-agent.service
  '';
in
{
  home.packages = [ (lib.hiPrio startAgent) ];

  systemd.user.services.rbw-agent = {
    Unit = {
      Description = "rbw's unlocked vault";
      X-SwitchMethod = "keep-old";
    };
    Service = {
      Type = "forking";
      PIDFile = "%t/rbw/pidfile";
      ExecStart = lib.getExe' pkgs.rbw "rbw-agent";
    };
  };
}
