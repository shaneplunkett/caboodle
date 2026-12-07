{
  pkgs,
  lib,
  inputs,
}:
{
  skills = inputs.ai-skills.lib.skills.${pkgs.stdenv.hostPlatform.system};
  inherit (inputs.ai-skills.lib) prompts;

  inherit (import ./hooks { inherit pkgs lib; }) vexHooksFor linkedHooksFor linkedVexHooksFor;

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
