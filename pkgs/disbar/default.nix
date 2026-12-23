{
  lib,
  stdenvNoCC,
  fetchurl,
  libarchive,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "disbar";
  version = "1.6.0";

  src = fetchurl {
    url = "https://github.com/stuible/disbar/releases/download/v${finalAttrs.version}/Disbar-${finalAttrs.version}.zip";
    hash = "sha256-Zzl9I1oh9DLKYUSdUAOLgYY/zJOwTJCZA5yeQxEH/TE=";
  };

  nativeBuildInputs = [ libarchive ];
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications"
    bsdtar -xf "$src" -C "$out/Applications" Disbar.app
    runHook postInstall
  '';

  meta = {
    description = "Hide the macOS Protection Override indicator for trusted apps";
    homepage = "https://github.com/stuible/disbar";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
