{
  lib,
  fetchFromRadicle,
  callPackage,
  makeRustPlatform,
  rustBin,
  _7zz,
  alsa-lib,
  bash,
  binutils,
  bubblewrap,
  coreutils,
  curl,
  fontconfig,
  git,
  glslang,
  gnutar,
  libglvnd,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  makeWrapper,
  pipewire,
  pkg-config,
  sqlite,
  systemd,
  unzip,
  vulkan-loader,
  wayland,
  xdg-utils,
  zstd,
}:
let
  rev = "868b0c824a88fde6517187d9b02a0397a2e3ffbc";
  march = "x86-64-v3";

  src = fetchFromRadicle {
    seed = "iris.radicle.network";
    repo = "z2K8fticzSEZb5PF9YDFk2GHY3V3b";
    inherit rev;
    hash = "sha256-n789cvslCxldicGaVO4IELAYph62Z7TET1Qqna0jl5E=";
  };

  radv = callPackage ./radv.nix { inherit march rust src; };

  rust = rustBin.stable."1.100.1".minimal;
  rustPlatform = makeRustPlatform {
    cargo = rust;
    rustc = rust;
  };

  runtimeTools = [
    _7zz
    bash
    binutils
    bubblewrap
    coreutils
    curl
    git
    glslang
    gnutar
    systemd
    unzip
    xdg-utils
  ];

  runtimeLibs = [
    alsa-lib
    fontconfig
    libglvnd
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    pipewire
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage {
  pname = "pengvin";
  version = "0.3.3";
  inherit src;

  cargoHash = "sha256-4xVJVC2njYwRzZGYm/fJQnRRjd9r36a6PC9/tYloZxI=";
  cargoBuildFlags = [
    "-p"
    "pengvin"
  ];
  doCheck = false;

  env.RUSTFLAGS = "-C target-cpu=${march}";

  patches = [ ./nix-radv.patch ];

  postPatch = ''
    echo -n ${rev} > .snapshot
    substituteInPlace crates/pengvin-core/src/mesa.rs \
      --replace-fail -march=native -march=${march} \
      --replace-fail 'Self::Radv => "mesa-inst"' 'Self::Radv => "${radv}"'
  '';

  nativeBuildInputs = [
    git
    glslang
    makeWrapper
    pkg-config
  ];

  buildInputs = [
    sqlite
    zstd
  ];

  postInstall = ''
    for size in 256 512; do
      icons=$out/share/icons/hicolor/''${size}x''${size}/apps
      install -Dm644 crates/pengvin-gui/assets/icon-$size.png $icons/pengvin.png
      install -Dm644 crates/pengvin-gui/assets/title-$size.png $icons/pengvin-title.png
    done

    wrapProgram $out/bin/pengvin \
      --suffix PATH : ${lib.makeBinPath runtimeTools} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/pengvin" setup --dry-run --set=driver.vulkan=radv mesa \
      | grep -F "current in ${radv} (managed by Nix)"
    runHook postInstallCheck
  '';

  passthru = { inherit radv; };

  meta = {
    description = "Runs GTA VI on Linux over a patched RADV";
    homepage = "https://radicle.network/nodes/iris.radicle.network/rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b";
    license = lib.licenses.gpl3Plus;
    mainProgram = "pengvin";
    platforms = [ "x86_64-linux" ];
  };
}
