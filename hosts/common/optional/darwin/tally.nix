{
  config,
  inputs,
  lib,
  ...
}:
#############################################################
#
#  Ingest token for tally
#
#  Decryption only. The omp extension reads the token from the path named in
#  ~/.omp/agent/tally/config.json, which home/jhl/common/optional/ai/tally.nix
#  generates.
#
#  WARNING: the key name below and tally.tokenFile's default
#     (/run/secrets/tally/token) are synced by hand.
#
#  Filling in the ciphertext (token from the Devices page of the dashboard):
#    just sops-edit shared
#
#      tally:
#          token: tly_xxxxxxxx
#
#############################################################
let
  sopsFile = "${inputs.nix-secrets}/secrets/shared.yaml";
in {
  assertions = [
    {
      assertion =
        builtins.pathExists sopsFile
        && lib.hasInfix "tally:\n    token:" (builtins.readFile sopsFile);
      message = ''
        hosts/common/optional/darwin/tally.nix is imported, but
        secrets/shared.yaml has no tally.token yet.

          just sops-edit shared

            tally:
                token: tly_xxxxxxxx

        Then cd ../nix-secrets && git add -A && git commit && git push
        and back here run just update-nix-secrets.
      '';
    }
  ];

  # Owned by the user: the omp extension runs as the user.
  sops.secrets."tally/token" = {
    inherit sopsFile;
    owner = config.hostSpec.username;
    mode = "0400";
  };
}
