{ inputs, lib, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ../modules/workstation
    ../modules/workstation/nixos/locale.nix
    ../modules/workstation/nixos/nix-ld.nix
    ../modules/services/vex-code
  ];

  users.users.shane = {
    isNormalUser = true;
    description = "Shane Plunkett";
    openssh.authorizedKeys.keyFiles = [ ../modules/workstation/authorized-keys ];
  };

  home-manager.users.shane = import ../home/shane/homecode.nix;

  programs.nh.clean = {
    dates = lib.mkForce "weekly";
    extraArgs = lib.mkForce "--keep 2 --no-gcroots";
  };
}
