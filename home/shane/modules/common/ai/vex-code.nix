{
  config,
  lib,
  palette,
  pkgs,
  ...
}:
let
  inherit (config.home) homeDirectory;
  inherit (palette) withHash;
  codex = lib.getExe config.programs.codex.package;
  jq = lib.getExe pkgs.jq;
  settings = lib.escapeShellArg "${homeDirectory}/.t3/userdata/settings.json";
  retiredProviders = [
    "codexCode"
    "codexBare"
  ];
  retire = lib.escapeShellArg ''
    del(.providerInstances[$retired[]])
    | if (.reviewGuideModelSelection.instanceId as $id | $retired | index($id))
      then .reviewGuideModelSelection.instanceId = "codex"
      else .
      end
  '';
in
{
  home.activation.t3codeRetiredProviders = lib.hm.dag.entryAfter [ "t3codeSettingsActivation" ] ''
    if [ -z "''${DRY_RUN:-}" ] && [ -s ${settings} ]; then
      tmp="$(mktemp ${settings}.XXXXXX)"
      if ${jq} --argjson retired ${lib.escapeShellArg (builtins.toJSON retiredProviders)} ${retire} ${settings} > "$tmp"; then
        chmod 600 "$tmp"
        mv "$tmp" ${settings}
      else
        rm -f "$tmp"
        echo "Couldn't retire providers in "${settings} >&2
      fi
    fi
  '';

  programs.t3code.userSettings = {
    defaultModelSelection.instanceId = "claudeAgent";

    providerInstances = {
      codex = {
        driver = "codex";
        displayName = "Codex";
        accentColor = withHash.red;
        enabled = true;
        usageAccess = "allowed";
        config = {
          enabled = true;
          binaryPath = codex;
          homePath = "${homeDirectory}/${config.vex.ai.codex.configDir}";
        };
      };

      claudeAgent = {
        driver = "claudeAgent";
        displayName = "Claude";
        enabled = true;
        usageAccess = "allowed";
        config = {
          enabled = true;
          binaryPath = lib.getExe config.programs.claude-code.finalPackage;
          # Empty so T3 leaves CLAUDE_CONFIG_DIR unset, matching the
          # terminal. Setting it, even to ~/.claude, moves the macOS
          # keychain entry to "Claude Code-credentials-<hash>" and the
          # spawned CLI reports "Not logged in". Kept as "" rather than
          # dropped because activation merges into the existing settings.
          homePath = "";
        };
      };
    };
  };
}
