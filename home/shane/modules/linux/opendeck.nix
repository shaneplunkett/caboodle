{ lib, pkgs, ... }:
{
  home.packages = [ pkgs.opendeck ];

  systemd.user.services.opendeck = {
    Unit = {
      Description = "OpenDeck Stream Deck software";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe pkgs.opendeck} --hide";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.opendeck-reconnect = {
    Unit.Description = "Restart OpenDeck when the Stream Deck is plugged in";
    Service = {
      Type = "oneshot";
      ExecStart = "${lib.getExe' pkgs.systemd "systemctl"} --user --no-block try-restart opendeck.service";
    };
  };
}
