{
  config,
  hostSpec,
  lib,
  pkgs,
  ...
}:
#############################################################
#
#  Git
#
#  Identity comes from hostSpec (sourced from nix-secrets); the signing key
#  comes from the options in modules/home/ssh-keys.nix.
#
#  gpg.ssh.program wraps ssh-keygen: on `-Y sign`, if the agent holds one of
#  sshKeys.agentSigningKeys, the `-f` key is swapped for it. Everything else
#  passes through to ssh-keygen on PATH unchanged.
#
#############################################################
let
  agentKeyFiles = map (k: "${pkgs.writeText "git-agent-signing-key.pub" k}") config.sshKeys.agentSigningKeys;

  sshKeygen = pkgs.writeShellScript "git-ssh-keygen" ''
    # git runs: <program> -Y sign -n git -f <key> [-U] <file>
    if [ "''${1-}" = -Y ] && [ "''${2-}" = sign ] && agent=$(ssh-add -L 2>/dev/null); then
      for key in ${lib.escapeShellArgs agentKeyFiles}; do
        read -r type blob _ < "$key"
        if printf '%s\n' "$agent" | grep -qF "$type $blob"; then
          args=()
          while [ $# -gt 0 ]; do
            if [ "$1" = -f ]; then
              args+=(-f "$key")
              shift 2
            else
              args+=("$1")
              shift
            fi
          done
          set -- "''${args[@]}"
          break
        fi
      done
    fi
    exec ssh-keygen "$@"
  '';
in {
  programs.git = {
    enable = true;

    settings = {
      user = {
        name = hostSpec.userFullName;
        email = hostSpec.email.user;
        signingKey = "~/.ssh/${config.sshKeys.primary}.pub";
      };
      init.defaultBranch = "main";
      pull.rebase = false;
      submodule.recurse = true;
      core.editor = "vim";
      commit.gpgSign = true;
      gpg = {
        format = "ssh";
        ssh.allowedSignersFile = "~/.ssh/allowed_signers";
        ssh.program = "${sshKeygen}";
      };
    };
  };
}
