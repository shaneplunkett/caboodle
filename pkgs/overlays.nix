{ inputs }:
let
  mkProjectPackages =
    system: pkgs:
    import ./. {
      inherit pkgs;
      vexCodeSrc = inputs.vex-code;
      rustBin = inputs.rust-overlay.lib.mkRustBin { } pkgs;
      isLinux = inputs.nixpkgs.lib.hasSuffix "-linux" system;
      isDarwin = inputs.nixpkgs.lib.hasSuffix "-darwin" system;
      isX86Linux = system == "x86_64-linux";
    };
in
[
  (
    _final: prev:
    let
      inherit (prev.stdenv.hostPlatform) system;
      aiPackages = inputs.llm-agents.packages.${system} or { };
    in
    (prev.lib.optionalAttrs (builtins.hasAttr "codex" aiPackages) {
      inherit (aiPackages) codex;
    })
    // (prev.lib.optionalAttrs (builtins.hasAttr "claude-code" aiPackages) {
      claude-code = prev.callPackage ./claude-code { inherit (aiPackages) claude-code; };
    })
    // prev.lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
      inherit (aiPackages) chatgpt claude-desktop;
    }
  )
  (final: prev: mkProjectPackages prev.stdenv.hostPlatform.system final)
  (
    _final: prev:
    prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      gfxstream = prev.gfxstream.overrideAttrs (old: {
        postPatch = old.postPatch + ''
          substituteInPlace host/gl/glestranslator/EGL/MacNative.m \
            --replace-fail 'IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;' 'IOSurfaceRef surface = iosurface;'
        '';
      });
    }
  )
  (final: prev: {
    gam = prev.gam.overridePythonAttrs { pname = "gam7"; };
    sesh = prev.sesh.override { buildGo127Module = final.buildGo126Module; };
    rbw = prev.rbw.overrideAttrs (
      finalAttrs: old: {
        version = "1.15.0";
        src = final.fetchzip {
          url = "https://git.tozt.net/rbw/snapshot/rbw-${finalAttrs.version}.tar.gz";
          hash = "sha256-N/s1flB+s2HwEeLsf7YlJG+5TJgP8Wu7PHNPWmVfpIo=";
        };
        cargoHash = "sha256-N4IxnAXDvD+vp3LUB9CKYM+1C5i1Flihk+Pfb2c5IWY=";
        meta = old.meta // {
          homepage = "https://crates.io/crates/rbw";
          changelog = "https://git.tozt.net/rbw/plain/CHANGELOG.md?id=${finalAttrs.version}";
        };
      }
    );
    ukmm =
      if prev.ukmm ? postPatch then
        prev.ukmm
      else
        prev.ukmm.overrideAttrs (old: {
          buildInputs = old.buildInputs ++ [ final.zstd ];
          postPatch = ''
            substituteInPlace ../ukmm-*-vendor/*/zarchive-*/build.rs \
              --replace-fail cargo:rustc-link-lib=static=zstd cargo:rustc-link-lib=zstd
          '';
        });
  })
]
