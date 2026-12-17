{
  appimageTools,
  curl,
  fetchurl,
  git,
  jq,
  lib,
  nix,
  openssl,
  writeShellApplication,
}:
let
  sources = lib.importJSON ./sources.json;
  releases = "https://dl.wisprflow.com/wispr-flow/linux/x64";

  releaseKeys = [
    "MCowBQYDK2VwAyEAwjuFOxA9xGRHOuuH22w4OECjO+KCW5vAssjJ3wVQ4d4="
    "MCowBQYDK2VwAyEAdtOefxgGsjyKjjPtoy8G0bZ/rtAtOB5lkofYFblT4Lk="
  ];

  updateScript = writeShellApplication {
    name = "update-wispr-flow";
    runtimeInputs = [
      curl
      git
      jq
      nix
      openssl
    ];
    text = ''
      work="$(mktemp -d)"
      trap 'rm -rf "$work"' EXIT

      curl --fail --silent --show-error ${releases}/latest.json > "$work/latest.json"
      version="$(jq --raw-output .version "$work/latest.json")"
      url="$(jq --raw-output .url "$work/latest.json")"
      sha256="$(jq --raw-output .sha256 "$work/latest.json")"
      jq --raw-output .signature "$work/latest.json" | base64 --decode > "$work/signature"
      printf 'wispr-flow-linux-update-v1\narch=x64\nversion=%s\nurl=%s\nsha256=%s\n' \
        "$version" "$url" "$sha256" > "$work/message"

      verified=""
      for key in ${lib.escapeShellArgs releaseKeys}; do
        printf -- '-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----\n' "$key" > "$work/key.pem"
        if openssl pkeyutl -verify -pubin -inkey "$work/key.pem" -rawin \
          -in "$work/message" -sigfile "$work/signature" > /dev/null 2>&1; then
          verified=1
        fi
      done
      if [ -z "$verified" ]; then
        echo "latest.json is not signed by Wispr's release key" >&2
        exit 1
      fi

      jq --null-input --arg version "$version" \
        --arg hash "$(nix hash convert --hash-algo sha256 --to sri "$sha256")" \
        '{ version: $version, hash: $hash }' \
        > "$(git rev-parse --show-toplevel)/pkgs/wispr-flow/sources.json"
    '';
  };
in
appimageTools.wrapType2 (finalAttrs: {
  pname = "wispr-flow";
  inherit (sources) version;

  src = fetchurl {
    url = "${releases}/WisprFlow-${finalAttrs.version}-x64.AppImage";
    inherit (sources) hash;
  };

  extraPkgs = pkgs: [
    pkgs.wl-clipboard
    pkgs.wtype
  ];

  extraInstallCommands = ''
    install -Dm644 ${finalAttrs.contents}/usr/share/icons/hicolor/512x512/apps/wispr-flow.png \
      $out/share/icons/hicolor/512x512/apps/wispr-flow.png
    install -Dm644 ${finalAttrs.contents}/ai.wispr.Flow.desktop \
      $out/share/applications/ai.wispr.Flow.desktop
    substituteInPlace $out/share/applications/ai.wispr.Flow.desktop \
      --replace-fail 'Exec=AppRun %u' 'Exec=wispr-flow %u'
  '';

  passthru = {
    inherit updateScript;
  };

  meta = {
    description = "Wispr Flow voice dictation";
    homepage = "https://wisprflow.ai/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "wispr-flow";
  };
})
