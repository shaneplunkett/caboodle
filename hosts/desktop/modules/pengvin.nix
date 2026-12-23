{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.pengvin ];

  home-manager.users.shane.xdg.desktopEntries = {
    pengvin-title = {
      name = "Grand Theft Auto VI";
      comment = "PengVIn, running the game in ~/Data/Games";
      exec = "pengvin run";
      icon = "pengvin-title";
      terminal = false;
      type = "Application";
      categories = [
        "Game"
        "AdventureGame"
      ];
      settings.StartupWMClass = "pengvin-title";
      actions.launcher = {
        name = "PengVIn Launcher";
        exec = "pengvin gui";
      };
    };
    pengvin = {
      name = "PengVIn Launcher";
      comment = "Settings, saves and mods for GTA VI";
      exec = "pengvin gui";
      icon = "pengvin";
      terminal = false;
      type = "Application";
      categories = [ "Game" ];
      settings.StartupWMClass = "pengvin";
    };
  };
}
