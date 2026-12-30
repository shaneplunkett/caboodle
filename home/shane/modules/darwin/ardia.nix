{ lib, pkgs, ... }:
let
  ardiaBundleId = "com.ardia.browser";
  handlerName = lib.last (lib.splitString "." ardiaBundleId);
in
{
  launchd.agents.default-browser = {
    enable = true;
    config = {
      ProgramArguments = [
        (lib.getExe pkgs.defaultbrowser)
        handlerName
      ];
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 60;
    };
  };
}
