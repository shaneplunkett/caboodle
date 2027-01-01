{
  pkgs,
  lib,
  inputs,
}:
{
  skills = inputs.ai-skills.lib.skills.${pkgs.stdenv.hostPlatform.system};
  inherit (inputs.ai-skills.lib) prompts;

  claudePrivacy = {
    disableRemoteControl = true;
    env = {
      DISABLE_TELEMETRY = "1";
      DISABLE_ERROR_REPORTING = "1";
      DISABLE_FEEDBACK_COMMAND = "1";
    };
  };

  inherit (import ./hooks { inherit pkgs lib; }) vexHooksFor linkedHooksFor;

  mkSkillTree =
    {
      dir,
      skills,
      recursive ? false,
    }:
    lib.mapAttrs' (
      name: source:
      lib.nameValuePair "${dir}/${name}" {
        inherit source recursive;
        force = true;
      }
    ) skills;
}
