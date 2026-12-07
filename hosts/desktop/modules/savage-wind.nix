{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  swmm = inputs.swmmplus.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
    doCheck = false;
  };

  savage-wind = pkgs.writeShellApplication {
    name = "savage-wind";
    runtimeInputs = [ config.programs.appimage.package ];
    runtimeEnv.SAVAGEWIND_SWMM = lib.getExe' swmm "swmm";
    text = ''
      exec appimage-run "$HOME/Data/savage-wind/Savage_Wind.AppImage" "$@"
    '';
  };
in
{
  environment.systemPackages = [
    savage-wind
    swmm
  ];

  home-manager.users.shane =
    { config, ... }:
    let
      root = "${config.home.homeDirectory}/Data/savage-wind";
    in
    {
      xdg.dataFile = {
        savagewind.source = config.lib.file.mkOutOfStoreSymlink "${root}/data";
        SWMM.source = config.lib.file.mkOutOfStoreSymlink "${root}/swmm";
      };

      xdg.desktopEntries = {
        savage-wind = {
          name = "Breath of the Wild";
          comment = "Savage Wind, built from the dump in ~/Data/savage-wind";
          exec = "savage-wind";
          icon = "applications-games";
          terminal = false;
          type = "Application";
          categories = [
            "Game"
            "AdventureGame"
          ];
          actions.configuration = {
            name = "Savage Wind Configuration";
            exec = "savage-wind --config";
          };
        };
        swmm = {
          name = "SWMM+";
          comment = "Mod manager for Savage Wind";
          exec = "swmm";
          icon = "applications-games";
          terminal = false;
          type = "Application";
          categories = [
            "Game"
            "Utility"
          ];
        };
      };
    };
}
