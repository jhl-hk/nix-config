{pkgs, ...}:
#############################################################
#
#  opencode -- terminal AI coding agent, installed for testing
#
#  Package only; config in ~/.config/opencode stays unmanaged.
#
#############################################################
{
  home.packages = [pkgs.unstable.opencode];
}
