{ pkgs, ... }:
{
  home.packages = [ pkgs.paper-desktop ];

  xdg.mimeApps.defaultApplications."x-scheme-handler/paper" = "paper-desktop.desktop";
}
