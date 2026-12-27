{ pkgs, ... }:
{

  environment.systemPackages = with pkgs; [
    git
    wget
    home-manager
    gh
    gcc
    zip
    unzip
    psmisc
    (
      python3
      // {
        doc = python3.doc.overrideAttrs {
          preBuildSphinx = "cd Doc";
          sphinxRoot = ".";
        };
      }
    )
    yq-go
    lsof
    wl-clipboard
    openocd

    ffmpeg
    pulseaudio
  ];

}
