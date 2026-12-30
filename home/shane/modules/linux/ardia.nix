{ inputs, pkgs, ... }:
{
  home.packages = [ inputs.ardia.packages.${pkgs.stdenv.hostPlatform.system}.default ];

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "ardia.desktop";
      "x-scheme-handler/http" = "ardia.desktop";
      "x-scheme-handler/https" = "ardia.desktop";
    };
  };
}
