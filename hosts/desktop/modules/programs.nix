{ pkgs, ... }:
{
  imports = [ ../../../modules/workstation/nixos/nix-ld.nix ];

  programs = {
    neovim.defaultEditor = true;
    hyprland = {
      enable = true;
      xwayland.enable = true;
    };
    appimage = {
      enable = true;
      binfmt = true;
    };
    # Backend for Noctalia's noctalia/screen_recorder plugin.
    gpu-screen-recorder.enable = true;
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    WLR_RENDERER_ALLOW_SOFTWARE = "1";
  };

  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-cosmic
    ];
    # Hyprland's own routing, except open/save dialogs go to COSMIC's portal:
    # a standalone picker, themed Catppuccin in home/shane/modules/linux/cosmic.nix.
    config.hyprland = {
      default = [
        "hyprland"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [ "cosmic" ];
    };
  };
}
