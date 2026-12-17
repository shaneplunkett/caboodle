{ lib, pkgs, ... }:
let
  inherit (lib.generators) mkLuaInline;

  dictation = method: {
    _args = [
      "mouse:275"
      (mkLuaInline ''hl.dsp.exec_cmd("busctl --user call ai.wispr.Flow /ai/wispr/Flow ai.wispr.Flow.Dictation ${method}")'')
    ]
    ++ lib.optional (method == "Stop") { release = true; };
  };
in
{
  home.packages = [ pkgs.wispr-flow ];

  xdg.mimeApps.defaultApplications."x-scheme-handler/wispr-flow" = "ai.wispr.Flow.desktop";

  wayland.windowManager.hyprland.settings = {
    bind = [
      (dictation "Start")
      (dictation "Stop")
    ];

    window_rule = [
      {
        match = {
          class = "^wispr-flow$";
          title = "^(Wispr Flow|Flow Hub)$";
        };
        float = true;
        center = true;
      }
      {
        match = {
          class = "^wispr-flow$";
          title = "^(Status|Flow Status Indicator)$";
        };
        border_size = 0;
        no_blur = true;
        no_shadow = true;
      }
    ];
  };
}
