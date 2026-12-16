{lib, ...}:
#############################################################
#
#  ~/.ssh/authorized_keys (standalone home-manager lane)
#
#  Owns the whole file. Keys come from
#  hosts/common/users/jhl/authorized-keys.nix, the list the darwin
#  ssh-server.nix uses. Imported by the Linux standalone hosts.
#
#############################################################
{
  home.file.".ssh/authorized_keys" = {
    force = true;
    text =
      lib.concatLines
      (import (lib.custom.relativeToRoot "hosts/common/users/jhl/authorized-keys.nix"));
  };
}
