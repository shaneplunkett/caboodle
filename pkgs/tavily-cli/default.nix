{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
  versionCheckHook,
}:
buildNpmPackage (finalAttrs: {
  pname = "tavily-cli";
  version = "1.0.2";

  src = fetchFromGitHub {
    owner = "tavily-ai";
    repo = "cli";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7TRinNOIFutLGXHXiqPoPRD8QS49ievZFrhZ06Jyd2g=";
  };

  npmDepsHash = "sha256-e2RW7tOWolTRinDQ2Yj8LgBIxeycFvJUfbM7F3uT1PA=";
  npmDepsFetcherVersion = 2;

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Official Tavily CLI — search, extract, crawl, map, and research the web from the terminal (tvly)";
    homepage = "https://github.com/tavily-ai/cli";
    license = lib.licenses.mit;
    mainProgram = "tvly";
  };
})
