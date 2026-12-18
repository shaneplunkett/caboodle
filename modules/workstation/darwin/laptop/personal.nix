{ pkgs, ... }:
{
  homebrew.casks = [
    "moonlight"
    "steam"
    "wispr-flow"
  ];

  environment.systemPackages = [ pkgs.signal-desktop ];
}
