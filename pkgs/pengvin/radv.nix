{
  lib,
  stdenv,
  fetchFromGitLab,
  bison,
  expat,
  flex,
  git,
  glslang,
  jq,
  libdrm,
  libx11,
  libxau,
  libxcb,
  libxdmcp,
  libxext,
  libxrandr,
  libxrender,
  libxshmfence,
  meson,
  ninja,
  pkg-config,
  python3,
  systemd,
  wayland,
  wayland-protocols,
  wayland-scanner,
  xorgproto,
  zlib,
  zstd,
  march,
  src,
}:
let
  pengvin = src;
  tag = "mesa-26.3.1";
  rev = "fec8830e9c94b1d67f3d8469467d5529fb2978cd";
in
stdenv.mkDerivation {
  pname = "pengvin-radv";
  version = lib.removePrefix "mesa-" tag;

  src = fetchFromGitLab {
    domain = "gitlab.freedesktop.org";
    owner = "mesa";
    repo = "mesa";
    inherit rev;
    hash = "sha256-wOftyyAhQT/gtCZrmVPnqkSPvUKJlSExTe0++5MZj44=";
  };

  nativeBuildInputs = [
    bison
    flex
    git
    glslang
    jq
    meson
    ninja
    pkg-config
    (python3.withPackages (ps: [
      ps.mako
      ps.packaging
      ps.pyyaml
    ]))
    wayland-scanner
  ];

  buildInputs = [
    expat
    libdrm
    libx11
    libxau
    libxcb
    libxdmcp
    libxext
    libxrandr
    libxrender
    libxshmfence
    systemd
    wayland
    wayland-protocols
    xorgproto
    zlib
    zstd
  ];

  postPatch = ''
    grep -qF '"${tag}"' ${pengvin}/crates/pengvin-core/src/radv.rs
    grep -qF '"${rev}"' ${pengvin}/crates/pengvin-core/src/radv.rs

    git init -q
    git add -A
    git -c maintenance.auto=false -c user.name=nix -c user.email=nix@localhost commit -qm ${tag}
    git apply --index ${pengvin}/patches/mesa.patch
    tree=$(git write-tree)
    buildId=$(
      {
        echo ${tag}
        git diff --full-index --no-color --no-ext-diff HEAD -- . \
          ':(exclude)src/amd/vulkan/winsys' ':(exclude)src/vulkan/wsi'
      } | sha1sum | cut -d' ' -f1
    )
    rm -r .git
    patchShebangs .
  '';

  mesonAutoFeatures = "auto";

  preConfigure = ''
    mapfile -t options < <(
      sed -n '/^const OPTIONS/,/^];/s/^    "\(.*\)",$/\1/p' ${pengvin}/crates/pengvin-core/src/radv.rs \
        | sed 's/-march=native/-march=${march}/'
    )
    mesonFlagsArray+=("''${options[@]}" "-Dradv-build-id=$buildId")
  '';

  postInstall = ''
    schema=$(sed -n 's/^#define PV_SCHEMA \(0x[0-9a-f]*\)ull$/\1/p' ../src/amd/vulkan/pengvin_probe.h)
    patch=$(sha256sum ${pengvin}/patches/mesa.patch | cut -d' ' -f1)
    jq -n \
      --arg tree "$tree" \
      --arg pin "${rev} $patch" \
      --arg options "''${options[*]}" \
      '{ $tree, $pin, $options, probe_schema: null }' \
      | sed "s/null/$(printf '%u' "$schema")/" > $out/.pengvin.json
    echo "RADV build id $buildId"
    cat $out/.pengvin.json
  '';

  meta = {
    description = "Mesa's RADV with the patch PengVIn needs";
    homepage = "https://gitlab.freedesktop.org/mesa/mesa";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
}
