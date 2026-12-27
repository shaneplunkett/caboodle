{
  inputs,
  lib,
  nodes,
  pkgs,
  ...
}:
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

  home-manager.users.shane = {
    imports = [
      ../home/shane/homecode.nix
      inputs.nix-config-private.homeManagerModules.workScoped
    ];

    programs.ssh.settings = lib.mapAttrs (_: node: {
      HostName = lib.mkForce node.config.homelab.lanAddress;
    }) (lib.filterAttrs (_: node: node.config.homelab.lanAddress != null) nodes);
  };

  environment.systemPackages = with pkgs; [
    bun
    gcc
    gh
    imagemagick
    lsof
    p7zip
    psmisc
    python3
    rsync
    unzip
    wget
    xz
    yq-go
    zip
  ];

  services.resolved.dnsDelegates.tailnet.Delegate = {
    DNS = "100.100.100.100";
    Domains = "~tail1d49f8.ts.net";
  };

  programs.ssh.knownHosts."github.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

  nix.settings =
    let
      gib = n: n * 1024 * 1024 * 1024;
    in
    {
      min-free = gib 40;
      max-free = gib 80;
    };

  programs.nh.clean = {
    dates = lib.mkForce "weekly";
    extraArgs = lib.mkForce "--keep 2 --no-gcroots";
  };
}
