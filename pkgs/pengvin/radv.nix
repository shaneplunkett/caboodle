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
  rust,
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
    rust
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
    {
      sed -e '/^#\[serde/d' -e 's/, serde::Serialize, serde::Deserialize//' \
        -e 's/-march=native/-march=${march}/g' ${pengvin}/crates/pengvin-core/src/mesa.rs
      sed -n '/^const WITHOUT_SHADERS/,/^];/p' ${pengvin}/apps/pengvin/src/setup/mesa.rs
      cat <<'RS'
    fn main() {
        assert_eq!(TAG, "${tag}");
        assert_eq!(COMMIT, "${rev}");
        let driver = Driver::Radv;
        let patch = include_bytes!("${pengvin}/patches/mesa.patch");
        std::fs::write("radv.patch", part_for(driver, patch)).unwrap();
        std::fs::write("options", driver.options()).unwrap();
        for path in WITHOUT_SHADERS { println!("{path}"); }
        for path in foreign(driver) { println!(":(exclude){path}"); }
    }
    RS
    } | rustc --edition=2024 -o "$TMPDIR/radv" -
    (cd "$TMPDIR" && ./radv > excludes)
    mapfile -t excludes < "$TMPDIR/excludes"
    read -ra options <<< "$(cat "$TMPDIR/options")"

    git init -q
    git add -A
    git -c maintenance.auto=false -c user.name=nix -c user.email=nix@localhost commit -qm ${tag}
    git apply --index ${pengvin}/patches/mesa.patch
    tree=$(git write-tree)
    buildId=$(
      {
        echo ${tag}
        git diff --full-index --no-color --no-ext-diff HEAD -- . "''${excludes[@]}"
      } | sha1sum | cut -d' ' -f1
    )
    rm -r .git
    patchShebangs .
  '';

  mesonAutoFeatures = "auto";

  preConfigure = ''
    mesonFlagsArray+=("''${options[@]}" "-Dradv-build-id=$buildId")
  '';

  postInstall = ''
    schema=$(sed -n 's/^#define PV_SCHEMA \(0x[0-9a-f]*\)ull$/\1/p' ../src/amd/vulkan/pengvin_probe.h)
    patch=$(sha256sum "$TMPDIR/radv.patch" | cut -d' ' -f1)
    abi=$(awk '/^#define VK_UNIFIED_MEMORY_ABI_VERSION_PENGVIN / {print $3}' ../src/vulkan/runtime/vk_unified_memory.h)
    modules=$(awk '/^#define PVIR_VERSION / {sub(/u$/, "", $3); print $3}' ../src/compiler/spirv/pvir.h)
    jq -n \
      --arg tree "$tree" \
      --arg pin "${rev} $patch" \
      --arg options "''${options[*]}" \
      --argjson probe_schema "$(printf '%u' "$schema")" \
      --argjson abi "$abi" \
      --argjson shader_modules "$modules" \
      '{ $tree, $pin, $options, $probe_schema, $abi, $shader_modules }' > $out/.pengvin.json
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
