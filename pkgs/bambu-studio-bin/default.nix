{
  lib,
  fetchurl,
  appimageTools,
  glib-networking,
  makeWrapper,
}:

let
  version = "02.09.02.65";
  build = "20261208142859";
in
appimageTools.wrapType2 (finalAttrs: {
  pname = "bambu-studio-bin";
  inherit version;

  src = fetchurl {
    url = "https://github.com/bambulab/BambuStudio/releases/download/v${version}/BambuStudio_ubuntu24.04-v${version}-${build}.AppImage";
    hash = "sha256-epT+1ehRFX3W7BiHenZX3W1kByhMWSc20xRFVe1bwEw=";
  };

  extraPkgs = pkgs: [
    pkgs.glib-networking
    pkgs.libsoup_3
    pkgs.libwebp
    pkgs.webkitgtk_4_1
  ];

  nativeBuildInputs = [ makeWrapper ];

  extraInstallCommands = ''
    mv $out/bin/bambu-studio-bin $out/bin/bambu-studio

    install -m 444 -D ${finalAttrs.contents}/BambuStudio.desktop \
      $out/share/applications/BambuStudio.desktop
    substituteInPlace $out/share/applications/BambuStudio.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=bambu-studio'

    install -m 444 -D ${finalAttrs.contents}/BambuStudio.png \
      $out/share/icons/hicolor/192x192/apps/BambuStudio.png

    ln -s ${finalAttrs.src} $out/share/bambu-studio.AppImage

    wrapProgram $out/bin/bambu-studio \
      --prefix GIO_EXTRA_MODULES : ${glib-networking}/lib/gio/modules \
      --set SSL_CERT_FILE /etc/ssl/certs/ca-bundle.crt
  '';

  meta = {
    description = "Official Bambu Lab slicer, from its prebuilt AppImage";
    homepage = "https://github.com/bambulab/BambuStudio";
    license = lib.licenses.agpl3Only;
    mainProgram = "bambu-studio";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
