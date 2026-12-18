{ lib, pkgs, ... }:
let
  devServer = pkgs.writeShellApplication {
    name = "dev-server";
    text = ''
      export PATH="$PATH:${
        lib.makeBinPath [
          pkgs.nodejs_24
          pkgs.pnpm
          pkgs.bun
          pkgs.yarn
        ]
      }"
      exec ${lib.getExe pkgs.python3} -I ${./dev-server.py}
    '';
  };
  handover = lib.mkAfter ''

    # T3 previews on code

    Shane often comes back hours later. For a web change, run and test the
    app in this worktree as needed. Before handing back, stop only the
    temporary servers you started. Leave Shane's servers alone. Don't loop,
    schedule restarts or keep the thread working just to hold a preview open.

    Leave the worktree ready to run again, including dependencies and any
    repeatable demo setup. Tell Shane which Project Script to press and what
    to look at. Dev runs the package's dev script on demand. If the project
    needs a different command, check its saved scripts before promising a
    button. Flag any missing setup or in-memory state that won't survive.
    If Shane explicitly asks to keep a server running, agree its lifetime.
  '';
in
{
  home.packages = [ devServer ];
  programs.claude-code.context = handover;
  programs.codex.context = handover;
  programs.t3code.userSettings.defaultProjectScripts = [
    {
      id = "dev";
      name = "Dev";
      icon = "play";
      command = "dev-server";
      runOnWorktreeCreate = false;
      stopOnSettle = true;
    }
  ];
}
