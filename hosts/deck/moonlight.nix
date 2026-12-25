{ pkgs, ... }:
let
  guard = "${pkgs.python3}/bin/python3 -I ${./moonlight_wifi.py}";
in
{
  environment.systemPackages = [ pkgs.moonlight-qt ];

  systemd.services.moonlight-wifi = {
    description = "Pause Wi-Fi roaming scans while Moonlight is open";
    wantedBy = [ "multi-user.target" ];
    after = [ "wpa_supplicant.service" ];
    path = [
      pkgs.procps
      pkgs.systemd
    ];
    serviceConfig = {
      ExecStart = guard;
      ExecStopPost = "${guard} restore";
      Restart = "on-failure";
      RestartSec = 5;
      RuntimeDirectory = "moonlight-wifi";
      RuntimeDirectoryMode = "0700";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      RestrictAddressFamilies = [ "AF_UNIX" ];
      CapabilityBoundingSet = "";
    };
  };

  system.extraDependencies = [
    (pkgs.runCommand "moonlight-wifi-tests" { } ''
      cp ${./moonlight_wifi.py} moonlight_wifi.py
      cp ${./test_moonlight_wifi.py} test_moonlight_wifi.py
      ${pkgs.python3}/bin/python3 test_moonlight_wifi.py
      touch "$out"
    '')
  ];
}
