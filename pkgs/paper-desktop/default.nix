{
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  autoPatchelfHook,
  cairo,
  cups,
  curl,
  dbus,
  dpkg,
  expat,
  fetchurl,
  git,
  glib,
  gtk3,
  jq,
  lib,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libpulseaudio,
  libsecret,
  libuuid,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxtst,
  makeWrapper,
  nspr,
  nss,
  pango,
  pipewire,
  stdenv,
  systemdLibs,
  vulkan-loader,
  wayland,
  writeShellApplication,
  xdg-utils,
  yq-go,
}:
let
  sources = lib.importJSON ./sources.json;
  releases = "https://download.todesktop.com/2601167vjw8xe";

  updateScript = writeShellApplication {
    name = "update-paper-desktop";
    runtimeInputs = [
      curl
      git
      jq
      yq-go
    ];
    text = ''
      deb="$(curl --fail --silent --show-error ${releases}/latest-linux.yml \
        | yq --output-format json '.files[] | select(.url | test("-amd64\\.deb$"))')"
      jq --null-input --argjson deb "$deb" '
        $deb.url | capture("^paper-desktop-(?<version>.+)-build-(?<build>.+)-amd64\\.deb$")
        + { hash: "sha512-\($deb.sha512)" }
      ' > "$(git rev-parse --show-toplevel)/pkgs/paper-desktop/sources.json"
    '';
  };
in
stdenv.mkDerivation {
  pname = "paper-desktop";
  inherit (sources) version;

  src = fetchurl {
    url = "${releases}/paper-desktop-${sources.version}-build-${sources.build}-amd64.deb";
    inherit (sources) hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxtst
    nspr
    nss
    pango
    stdenv.cc.cc
  ];

  runtimeDependencies = [
    libGL
    libnotify
    libpulseaudio
    libsecret
    libuuid
    pipewire
    systemdLibs
    vulkan-loader
    wayland
  ];

  unpackCmd = "dpkg --fsys-tarfile $curSrc | tar --extract --no-same-permissions";
  sourceRoot = ".";

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib" "$out/share"
    cp -a opt/Paper "$out/lib/paper"
    cp -a usr/share/icons "$out/share/icons"
    rm "$out/lib/paper/chrome-sandbox"

    install -Dm644 usr/share/applications/paper-desktop.desktop \
      "$out/share/applications/paper-desktop.desktop"
    substituteInPlace "$out/share/applications/paper-desktop.desktop" \
      --replace-fail "Exec=/bin/sh -c '/opt/Paper/paper-desktop \$(unshare -Ur true 2>/dev/null || echo --no-sandbox) \"\$@\"' _ %U" \
        "Exec=paper-desktop %U"

    makeWrapper "$out/lib/paper/paper-desktop" "$out/bin/paper-desktop" \
      --prefix XDG_DATA_DIRS : "$GSETTINGS_SCHEMAS_PATH" \
      --suffix PATH : ${lib.makeBinPath [ xdg-utils ]} \
      --add-flags "--ozone-platform-hint=auto" \
      --add-flags "--enable-features=WaylandWindowDecorations"

    runHook postInstall
  '';

  passthru = {
    inherit updateScript;
  };

  meta = {
    description = "Design canvas built on web standards, with an MCP server for agents";
    homepage = "https://paper.design/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "paper-desktop";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
