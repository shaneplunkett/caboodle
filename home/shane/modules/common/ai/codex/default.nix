{
  config,
  pkgs,
  lib,
  aiHelpers,
  ...
}:
let
  inherit (config.home) homeDirectory;

  tomlFormat = pkgs.formats.toml { };

  codexPackage = pkgs.codex;
  codexConfigDir = ".codex";
  hookLinks = {
    inherit homeDirectory;
    dir = ".local/share/codex-hooks";
  };

  codexHooks = aiHelpers.linkedHooksFor "codex" hookLinks;

  codexSettings = {
    model = "gpt-6.3-astra";
    model_reasoning_effort = "high";
    model_context_window = 872000;
    project_doc_max_bytes = 65536;

    check_for_update_on_startup = false;
    analytics.enabled = false;
    feedback.enabled = false;
    otel.metrics_exporter = "none";
    model_instructions_file = "${./vex-base-instructions.md}";

    agents.max_concurrent_threads_per_session = 10;

    features = {
      chronicle = false;
      hooks = true;
      memories = false;

      multi_agent_v2 = {
        hide_spawn_agent_metadata = false;
        tool_namespace = "agents";
      };
    };

    plugins = lib.genAttrs config.vex.ai.codex.disabledPlugins (_: {
      enabled = false;
    });

    skills.config =
      map
        (path: {
          inherit path;
          enabled = false;
        })
        [
          "${homeDirectory}/${codexConfigDir}/skills/.system/imagegen/SKILL.md"
          "${homeDirectory}/${codexConfigDir}/skills/.system/plugin-creator/SKILL.md"
          "${homeDirectory}/${codexConfigDir}/skills/chronicle/SKILL.md"
        ];

    memories = {
      generate_memories = false;
      use_memories = false;
    };

    tui = {
      theme = "catppuccin-mocha";
      status_line = [
        "model-with-reasoning"
        "project-name"
        "git-branch"
        "run-state"
        "context-remaining"
        "task-progress"
      ];
      terminal_title = [
        "activity"
        "project-name"
        "git-branch"
        "thread-title"
      ];
    };

    shell_environment_policy."inherit" = "all";

    sandbox_mode = "danger-full-access";
    approval_policy = "never";

    projects."/home/shane/Projects/personal/caboodle".trust_level = "trusted";

    inherit (codexHooks) hooks;
  };

  codexConfigSeed = tomlFormat.generate "codex-config.toml" codexSettings;

  codexConfigMerger = pkgs.writeShellApplication {
    name = "codex-config-merge";
    runtimeInputs = [
      (pkgs.python3.withPackages (pythonPackages: [ pythonPackages.tomli-w ]))
    ];
    text = ''
            exec python3 - "$@" <<'PY'
      import pathlib
      import sys
      import tomllib

      import tomli_w

      REPLACE_SUBTREES = {
          ("agents",),
          ("hooks",),
          ("mcp_servers",),
          ("memories",),
      }


      def read_toml(path):
          if not path.exists():
              return {}
          with path.open("rb") as fh:
              return tomllib.load(fh)


      def merge(base, managed):
          for key, value in managed.items():
              if isinstance(value, dict) and isinstance(base.get(key), dict):
                  merge(base[key], value)
              else:
                  base[key] = value
          return base


      def delete_path(data, path):
          cursor = data
          for key in path[:-1]:
              child = cursor.get(key)
              if not isinstance(child, dict):
                  return
              cursor = child
          cursor.pop(path[-1], None)


      def leaf_paths(data, prefix=()):
          for key, value in data.items():
              path = prefix + (key,)
              if isinstance(value, dict):
                  yield from leaf_paths(value, path)
              else:
                  yield path


      managed_path = pathlib.Path(sys.argv[1])
      target_path = pathlib.Path(sys.argv[2])

      managed = read_toml(managed_path)
      target = read_toml(target_path)
      delete_path(target, ("features", "js_repl"))
      hook_state = target.get("hooks", {}).get("state")

      for path in REPLACE_SUBTREES:
          delete_path(target, path)
      if hook_state is not None:
          target.setdefault("hooks", {})["state"] = hook_state
      for path in leaf_paths(managed):
          is_replaced_subtree = any(
              path[: len(subtree)] == subtree for subtree in REPLACE_SUBTREES
          )
          if not is_replaced_subtree:
              delete_path(target, path)

      target_path.parent.mkdir(parents=True, exist_ok=True)
      target_path.write_bytes(tomli_w.dumps(merge(target, managed)).encode())
      PY
    '';
  };

  mutableConfigActivation =
    { dir, seed }:
    let
      configPath = "${homeDirectory}/${dir}/config.toml";
      managedConfigPath = "${homeDirectory}/${dir}/managed_config.toml";
      rulesPath = "${homeDirectory}/${dir}/rules/default.rules";
    in
    ''
      $DRY_RUN_CMD mkdir -p "${homeDirectory}/${dir}/rules"

      if [ -L "${configPath}" ]; then
        $DRY_RUN_CMD rm "${configPath}"
      fi
      if [ -f "${configPath}" ]; then
        $DRY_RUN_CMD chmod u+w "${configPath}"
      fi
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        ${codexConfigMerger}/bin/codex-config-merge "${seed}" "${configPath}"
      else
        $DRY_RUN_CMD merge managed Codex settings into "${configPath}"
      fi

      for legacyFile in \
        "${managedConfigPath}" \
        "${homeDirectory}/${dir}/vex.config.toml" \
        "${homeDirectory}/${dir}/hooks.json"
      do
        if [ -L "$legacyFile" ]; then
          $DRY_RUN_CMD rm "$legacyFile"
        fi
      done

      if [ -L "${rulesPath}" ]; then
        $DRY_RUN_CMD rm "${rulesPath}"
      fi
      if [ ! -e "${rulesPath}" ]; then
        $DRY_RUN_CMD cp "${./default.rules}" "${rulesPath}"
        $DRY_RUN_CMD chmod u+w "${rulesPath}"
      fi
    '';

in
{
  options.vex.ai.codex.configDir = lib.mkOption {
    type = lib.types.str;
    description = "Home-relative Codex config directory.";
  };

  options.vex.ai.codex.disabledPlugins = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    description = "Codex plugins to disable on this host.";
  };

  config = {
    vex.ai.codex.configDir = codexConfigDir;
    vex.ai.codex.disabledPlugins = [
      "chrome@openai-bundled"
      "documents@openai-primary-runtime"
      "pdf@openai-primary-runtime"
      "presentations@openai-primary-runtime"
      "sites@openai-bundled"
      "spreadsheets@openai-primary-runtime"
      "template-creator@openai-primary-runtime"
      "visualize@openai-bundled"
    ];

    home = {
      file =
        (aiHelpers.mkSkillTree {
          dir = "${codexConfigDir}/skills";
          inherit (aiHelpers) skills;
        })
        // codexHooks.files;

      activation.codexMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] (mutableConfigActivation {
        dir = codexConfigDir;
        seed = codexConfigSeed;
      });
    };

    programs = {
      fish.shellAliases = {
        cx = "codex";
        cxr = "codex resume --last";
      };

      codex = {
        enable = true;
        package = codexPackage;

        context = aiHelpers.prompts.personal;
        skills = { };
        settings = { };
        rules = { };
      };
    };
  };
}
