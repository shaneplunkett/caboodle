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
  rev = "2aba0df3a036603e61fdfbdd8408781f5c2bd4c9";
  march = "x86-64-v3";

  src = fetchFromRadicle {
    seed = "iris.radicle.network";
    repo = "z2K8fticzSEZb5PF9YDFk2GHY3V3b";
    inherit rev;
    hash = "sha256-Moirf8AmmBdxnlpvQHBgMyB40cGCfTf3RJlRY2tJ9PI=";
  };

  radv = callPackage ./radv.nix { inherit march src; };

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
  version = "0.3.1";
  inherit src;

  cargoHash = "sha256-VRIjp1DMWx2nr+8UZUwzB1Y/9OSnXObQlcasqTIHs+A=";
  cargoBuildFlags = [
    "-p"
    "pengvin"
  ];
  doCheck = false;

  env.RUSTFLAGS = "-C target-cpu=${march}";

  postPatch = ''
    echo -n ${rev} > .snapshot
    substituteInPlace crates/pengvin-core/src/radv.rs \
      --replace-fail -march=native -march=${march}
    substituteInPlace apps/pengvin/src/settings.rs \
      --replace-fail 'self.deps.join("mesa-inst")' 'PathBuf::from("${radv}")'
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

  passthru = { inherit radv; };

  meta = {
    description = "Runs GTA VI on Linux over a patched RADV";
    homepage = "https://radicle.network/nodes/iris.radicle.network/rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b";
    license = lib.licenses.gpl3Plus;
    mainProgram = "pengvin";
    platforms = [ "x86_64-linux" ];
  };
}
