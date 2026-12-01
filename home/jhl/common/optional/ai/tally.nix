{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
#############################################################
#
#  tally -- omp usage analytics (https://github.com/jhl-hk/tally)
#
#  Imported by ./omp.nix, so every host with omp reports to the server.
#
#  The extension is built from the pinned `tally` input with bun. It has no
#  npm dependencies: the only import, @tally/shared, is a workspace package,
#  linked into node_modules here, so the build needs no network.
#
#  ~/.omp/agent/tally/config.json carries the server URL and the path of the
#  decrypted ingest token, never the token itself. The directory stays
#  writable: the extension keeps state.json and sync.lock next to config.json.
#
#  WARNING: /run/secrets/tally/token is kept consistent **by hand** with the
#     sops.secrets key in hosts/common/optional/darwin/tally.nix (Macs).
#     Standalone hosts repoint tally.tokenFile in ../sops/standalone.nix.
#     A wrong path shows as "tally: not configured" in omp's status line.
#
#############################################################
let
  extension = pkgs.stdenvNoCC.mkDerivation {
    pname = "tally-omp";
    version = inputs.tally.shortRev or "dirty";
    src = inputs.tally;
    nativeBuildInputs = [pkgs.bun];
    buildPhase = ''
      runHook preBuild
      export HOME=$TMPDIR
      mkdir -p node_modules/@tally
      ln -s ../../packages/shared node_modules/@tally/shared
      bun packages/extension/build.ts
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm644 packages/extension/dist/tally.js $out/tally.js
      runHook postInstall
    '';
  };
in {
  options.tally.tokenFile = lib.mkOption {
    type = lib.types.str;
    default = "/run/secrets/tally/token";
    description = "Decrypted tally ingest token.";
  };

  config.home.file = {
    ".omp/agent/extensions/tally.js".source = "${extension}/tally.js";
    ".omp/agent/tally/config.json".source = (pkgs.formats.json {}).generate "tally-config.json" {
      url = "https://tally.jhl.hk";
      inherit (config.tally) tokenFile;
    };
  };
}
