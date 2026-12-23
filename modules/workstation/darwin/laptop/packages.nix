{
  pkgs,
  ...
}:

{
  environment.systemPackages = with pkgs; [
    disbar
    hidden-bar
  ];
}
