{ pkgs, ... }:
let
  libraries =
    p: with p; [
      fribidi
      libdecor
      libxscrnsaver
      libxtst
    ];

  totk-recomp = pkgs.buildFHSEnv (
    pkgs.appimageTools.defaultFhsEnvArgs
    // {
      name = "totk-recomp";
      targetPkgs = p: pkgs.appimageTools.defaultFhsEnvArgs.targetPkgs p ++ libraries p;
      runScript = pkgs.writeShellScript "totk-recomp" ''
        cd "$HOME/Games/totk-recomp/game"
        exec ./totk "$@"
      '';
    }
  );
in
{
  programs.appimage.package = pkgs.appimage-run.override { extraPkgs = libraries; };

  environment.systemPackages = [ totk-recomp ];

  home-manager.users.shane.xdg.desktopEntries.totk-recomp = {
    name = "Tears of the Kingdom";
    comment = "TotK Recomp, built from the dump in ~/Games/totk-recomp";
    exec = "totk-recomp";
    icon = "applications-games";
    terminal = false;
    type = "Application";
    categories = [
      "Game"
      "AdventureGame"
    ];
  };
}
