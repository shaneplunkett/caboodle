{ pkgs, ... }:
{
  imports = [
    ./modules/common
    ./dev-server
    ./rbw-agent.nix
  ];

  home = {
    username = "shane";
    homeDirectory = "/home/shane";
    stateVersion = "26.11";
    packages = [
      (pkgs.writeShellApplication {
        name = "ardia";
        runtimeInputs = [ pkgs.openssh ];
        text = ''
          exec ${pkgs.python3}/bin/python3 -I ${./ardia.py} "$@"
        '';
      })
    ];
    sessionVariables = {
      EDITOR = "nvim";
    };
  };

  programs.home-manager.enable = true;
  vex.ai.codex.disabledPlugins = [ "unified-computer-use@openai-bundled" ];
}
