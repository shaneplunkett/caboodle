{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (inputs) swmmplus;
  craneLib = swmmplus.inputs.crane.mkLib pkgs;
  ukmmRev = "d6a36e87542515c27870d5096c316ff6c0121e95";
  swmm = swmmplus.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
    doCheck = false;
    cargoVendorDir = craneLib.vendorCargoDeps {
      src = swmmplus.outPath;
      overrideVendorGitCheckout =
        crates: drv:
        if
          lib.any (crate: crate.source == "git+https://github.com/ustruct/ukmm?branch=swmm#${ukmmRev}") crates
        then
          drv.overrideAttrs {
            src = pkgs.fetchFromGitHub {
              owner = "NiceneNerd";
              repo = "ukmm";
              rev = ukmmRev;
              hash = "sha256-+tPKJvZ5HNpqYScI1MZ03u4lSdjCjawyWmK91Jb63r0=";
            };
          }
        else
          drv;
    };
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
