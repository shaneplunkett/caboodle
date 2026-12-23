{ pkgs, ... }:
{
  homebrew.casks = [
    "moonlight"
    "steam"
  ];

  environment.systemPackages = [
    pkgs.disbar
    pkgs.signal-desktop
  ];
}
