{
  claude-code,
  codex,
  fetchPnpmDeps,
  fetchurl,
  fish,
  lib,
  libsecret,
  lsof,
  patchelf,
  pkg-config,
  pnpm_12,
  rustPlatform,
  src,
  stdenv,
  t3code,
}:

let
  nodeArch =
    {
      x86_64 = "x64";
      aarch64 = "arm64";
    }
    .${stdenv.hostPlatform.parsed.cpu.name};

  linuxPrebuilds = [
    "*/node-pty/prebuilds/linux-${nodeArch}/pty.node"
    "*/@koromix/koffi-linux-${nodeArch}/linux_${nodeArch}/koffi.node"
    "*/onnxruntime-node/bin/napi-v6/linux/${nodeArch}/*"
    "*/@transcribe-cpp/linux-${nodeArch}-*/*.so"
  ];

  # nixpkgs' resource-monitor sidecar derives its sourceRoot from src.name.
  # Flake-input source trees carry no name attribute, so pin the "source"
  # unpack dir name stdenv produces for a /nix/store/*-source directory.
  namedSrc = src // {
    name = "source";
  };

  # The web build's third-party-licenses plugin downloads SPDX licence texts
  # unless they are already cached, and the build sandbox has no network.
  # Keep the revision and version in step with scripts/lib/third-party-licenses.ts.
  spdxLicenseListRevision = "c4a7237ec8f4654e867546f9f409749300f1bf4c";
  spdxLicenseListVersion = "v3.28.0";
  spdxLicenseHashes = {
    "Apache-2.0" = "sha256-iyt7wmfXAL6UCFzSyDA+Atj4ODKLKnMQ3DqIQNPKErs=";
    "BSD-2-Clause" = "sha256-h2hDpwacR4mNECQyo1vjMqRXz3r/gJTMsYqj315jQJI=";
    "BSD-3-Clause" = "sha256-RXYFS3RBfUAh/9ovY7h/3lJ5Hj7ZTu7yznkwJRtDcwE=";
    "CC0-1.0" = "sha256-gdRg6RFSHhS1Ky/Y4Gl5Wscx6JhspYpdKUFdzAHqoSU=";
    "ISC" = "sha256-VJTDV7IdtsBt1r1r1J1ldZINPVNDQE5vVFkWPmjn5Yo=";
    "MIT" = "sha256-fuCJ3MxiW/GLCrHoDgxLysVYeIT1viXZATuK1sYd1Dk=";
    "OFL-1.1" = "sha256-5X753vH8xzgoH9Qz9FsgLhX+07eWh0nTRyCdNky3408=";
    "Unlicense" = "sha256-itR5uQEH/xGJKbe09Fvk/axB/Aq0J6LEIbwwY52X4fs=";
  };
  spdxLicenseCache = lib.concatStrings (
    lib.mapAttrsToList (licenseId: hash: ''
      install -Dm644 ${
        fetchurl {
          url = "https://raw.githubusercontent.com/spdx/license-list-data/${spdxLicenseListRevision}/json/details/${licenseId}.json";
          inherit hash;
        }
      } .generated/third-party-licenses/spdx/${spdxLicenseListVersion}/${licenseId}.json
    '') spdxLicenseHashes
  );

  # SnapShots' Hyprland capture helper. Upstream only builds it in the
  # electron-builder pipeline, not in `build:desktop`.
  hyprlandSnapShot = rustPlatform.buildRustPackage {
    pname = "t3-hyprland-snap-shot";
    version = "0.1.0";
    src = namedSrc;
    sourceRoot = "${namedSrc.name}/native/hyprland-snap-shot";
    cargoHash = "sha256-oki1DAzUJ/8YIFhaJlw2wOukiQMcAaexdJqxDcFXFW4=";
    meta.mainProgram = "t3-hyprland-snap-shot";
  };

  resourceMonitor = rustPlatform.buildRustPackage {
    pname = "t3code-resource-monitor";
    version = "0.1.0";
    src = namedSrc;
    sourceRoot = "${namedSrc.name}/native/resource-monitor";
    cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";
    # This test compares against macOS's own ps and date. The build has no ps
    # on PATH, and its date is coreutils', which reads -r as a file.
    checkFlags = lib.optionals stdenv.hostPlatform.isDarwin [
      "--skip=mac_process_identities::reports_the_same_process_group_and_start_second_as_ps"
    ];
    meta.mainProgram = "t3-resource-monitor";
  };

  unwrapped = t3code.unwrapped.overrideAttrs (
    finalAttrs: previousAttrs: {
      pname = "vex-code-unwrapped";
      version = "0.1.2-vex.1";
      src = namedSrc;

      patches = (previousAttrs.patches or [ ]) ++ [
        ./patches/spellcheck-system-locale.patch
        ./patches/catppuccin-code-theme.patch
        ./patches/markdown-italics-primary.patch
        ./patches/body-text-follows-theme.patch
        ./patches/lockfile-undici-specifier.patch
      ];

      nativeBuildInputs =
        (previousAttrs.nativeBuildInputs or [ ])
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          patchelf
          pkg-config
        ];
      buildInputs =
        (previousAttrs.buildInputs or [ ])
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          libsecret
          stdenv.cc.cc.lib
        ];

      pnpmDeps = fetchPnpmDeps {
        pnpm = pnpm_12;
        inherit (finalAttrs)
          pname
          version
          src
          pnpmWorkspaces
          ;
        patches = [ ./patches/lockfile-undici-specifier.patch ];
        fetcherVersion = 5;
        hash = "sha256-BOXiyB77KQ1Yp7/v5T50ptvXt66pxukpJD49RAS7X/k=";
      };

      postPatch = ''
        substituteInPlace apps/desktop/src/app/DesktopEnvironment.ts \
          --replace-fail '? "Nightly" : "Beta";' '? "Nightly" : "Alpha";'

        # pnpm 11 defaults this to "install", which tries to repair the
        # workspace over the network when the build script starts.
        substituteInPlace pnpm-workspace.yaml \
          --replace-fail "packages:" $'verifyDepsBeforeRun: false\n\npackages:'

        ${spdxLicenseCache}
      ''
      + lib.optionalString stdenv.hostPlatform.isDarwin ''
        # Node 24/libuv can abort in kqueue when pnpm rebuilds several native
        # workspaces at once on Darwin. Serialising that rebuild avoids it.
        substituteInPlace pnpm-workspace.yaml \
          --replace-fail "verifyDepsBeforeRun: false" \
                         $'verifyDepsBeforeRun: false\nchildConcurrency: 1\nworkspaceConcurrency: 1'
      '';

      # The nixpkgs build runs Electron unpackaged, so the setup wizard copies
      # the helper from the source tree's cargo output path, not resources.
      postInstall =
        (previousAttrs.postInstall or "")
        + ''
          # Electron names the Keychain and libsecret entries that encrypt
          # saved connections after the app. nixpkgs renames it to t3code,
          # but this install's entries are under the Alpha name.
          desktop_package="$out/libexec/t3code/apps/desktop/package.json"
          jq '.productName = "T3 Code (Alpha)"' "$desktop_package" > package.json.tmp
          mv package.json.tmp "$desktop_package"
        ''
        + lib.optionalString stdenv.hostPlatform.isLinux ''
          install -Dm755 ${lib.getExe hyprlandSnapShot} \
            "$out"/libexec/t3code/native/hyprland-snap-shot/target/release/t3-hyprland-snap-shot
        '';

      postFixup =
        (previousAttrs.postFixup or "")
        + lib.optionalString stdenv.hostPlatform.isLinux ''
          for prebuild in ${lib.escapeShellArgs linuxPrebuilds}; do
            mapfile -d "" -t libraries < <(
              find "$out/libexec/t3code" -type f -path "$prebuild" -print0
            )
            if [ "''${#libraries[@]}" -eq 0 ]; then
              echo "no Linux ${nodeArch} prebuild matches $prebuild" >&2
              exit 1
            fi
            for library in "''${libraries[@]}"; do
              chmod u+w "$library"
              patchelf --add-rpath ${
                lib.makeLibraryPath [
                  stdenv.cc.cc.lib
                  stdenv.cc.libc
                ]
              } "$library"
            done
          done
        ''
        + ''
          wrapProgram "$out/bin/t3" \
            --prefix PATH : ${lib.makeBinPath [ lsof ]} \
            --set T3CODE_TELEMETRY_ENABLED false
          wrapProgram "$out/bin/t3code-desktop" \
            --prefix PATH : ${lib.makeBinPath [ lsof ]} \
            --set T3CODE_DISABLE_AUTO_UPDATE 1 \
            --set T3CODE_TELEMETRY_ENABLED false \
            --set SHELL ${lib.getExe fish}
        ''
        + lib.optionalString stdenv.hostPlatform.isDarwin ''
          # nixpkgs renames the bundle with upstream's stage label, so take
          # whichever one it built. The identifier stays on the Alpha name
          # because macOS keys permissions and Keychain access on it.
          apps=("$out"/Applications/*.app)
          if [ "''${#apps[@]}" -ne 1 ]; then
            echo "expected one app bundle, found ''${#apps[@]}" >&2
            exit 1
          fi
          old_app="''${apps[0]}"
          old_name="$(basename "$old_app" .app)"
          vex_app="$out/Applications/Vex Code (Alpha).app"
          info_plist="$old_app/Contents/Info.plist"

          substituteInPlace "$info_plist" \
            --replace-fail \
              "<string>org.nixos.$old_name</string>" \
              '<string>org.nixos.T3 Code (Alpha)</string>' \
            --replace-fail \
              "<string>$old_name</string>" \
              '<string>Vex Code (Alpha)</string>'
          mv "$old_app/Contents/MacOS/$old_name" "$old_app/Contents/MacOS/Vex Code (Alpha)"
          mv "$old_app" "$vex_app"
        '';

      passthru = previousAttrs.passthru // {
        inherit hyprlandSnapShot;
      };

      meta = previousAttrs.meta // {
        description = "Shane's personal fork of T3 Code";
        homepage = "https://github.com/shaneplunkett/vex-code";
        downloadPage = "https://github.com/shaneplunkett/vex-code";
        changelog = null;
      };
    }
  );
in
(t3code.override {
  inherit claude-code codex;
  enableClaude = true;
  t3code-unwrapped = unwrapped;
  t3code-resource-monitor = resourceMonitor;
}).overrideAttrs
  { pname = "vex-code"; }
