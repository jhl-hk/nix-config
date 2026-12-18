{pkgs, ...}:
#############################################################
#
#  Keymapp: ZSA keyboard flashing tool (Moonlander).
#  Imported by the standalone Linux hosts.
#
#  The udev rules in /etc/udev/rules.d/50-zsa.rules are
#  installed by hand; home-manager cannot write /etc.
#
#############################################################
{
  home.packages = [pkgs.keymapp];
}
