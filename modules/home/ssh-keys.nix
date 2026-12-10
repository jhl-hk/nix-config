{
  config,
  lib,
  ...
}:
#############################################################
#
#  SSH key selection
#
#  Which machine uses which private key is a per-host fact, and should not be
#  written as an `if hostname == "..."` conditional. Declared as an option, a
#  host file needs one line: `sshKeys.primary = "...";`.
#
#  Consumers: home/jhl/common/core/{ssh,git}.nix
#
#  The MBP's id_ykmini public key is inlined below (agentSigningKeys default).
#  It is a public key, not a secret.
#
#############################################################
{
  options.sshKeys = {
    primary = lib.mkOption {
      type = lib.types.str;
      default = "id_ed25519_sk_rk";
      description = ''
        Filename (no path) of the primary private key under ~/.ssh.
        Also used as git's ssh signing key (.pub is appended automatically).

        The default is the resident sk key; machines with a YubiKey 5C Nano
        plugged in override it to id_ykmini.
      '';
    };

    extra = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["id_yk5c" "id_shared"];
      description = "Extra key filenames to add to ssh-agent / IdentityFile.";
    };

    order = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [config.sshKeys.primary] ++ config.sshKeys.extra;
      defaultText = lib.literalExpression "[config.sshKeys.primary] ++ config.sshKeys.extra";
      description = "Key filenames in IdentityFile / ssh-agent load order.";
    };

    agentSigningKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIJQNckebiy38vNXE7nfuoXTMFXnqWhn0u99+FLiE/tzzAAAADXNzaDp5azVjLW1pbmk= Resident Key on MacBook"
      ];
      description = ''
        Public keys (full .pub lines) git signs with instead of the primary
        key when the ssh-agent holds one; the first match wins.

        The default is the MBP's id_ykmini, so a session that arrives with
        the MBP's forwarded agent (ssh -A, rex forward ssh-agent) signs with
        the MBP's resident key. Without a match, git signs with the primary key.
      '';
    };
  };
}
