_: {
  imports = [ ./modules/common ];

  home = {
    username = "shane";
    homeDirectory = "/home/shane";
    stateVersion = "26.11";
    sessionVariables = {
      EDITOR = "nvim";
    };
  };

  programs.home-manager.enable = true;
  vex.ai.codex.disabledPlugins = [ "unified-computer-use@openai-bundled" ];
}
