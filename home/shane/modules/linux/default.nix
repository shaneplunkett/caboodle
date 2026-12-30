{
  lib,
  shell,
  ...
}:
{

  imports = [

    ./theme.nix
    ./ardia.nix
    ./files.nix
    ./cosmic.nix
    ./packages.nix
    ./linear.nix
    ./paper.nix
    ../vesktop.nix
    ./waydroid.nix
    ./hyprland.nix
    ./vicinae.nix
    ./taildrop.nix
    ./screen-share.nix
    ./opendeck.nix
    ./wispr-flow.nix
  ]

  ++ lib.optionals (shell == "noctalia") [
    ./noctalia.nix
  ];

}
