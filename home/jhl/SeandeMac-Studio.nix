{...}:
#############################################################
#
#  home: jhl @ SeandeMac-Studio
#
#############################################################
{
  imports = [
    ./common/core
    ./common/optional/editors/zed.nix
    ./common/optional/editors/typora.nix
    ./common/optional/ai/omp.nix
    # Needs hosts/common/optional/darwin/firefox.nix on the system side.
    ./common/optional/desktop/firefox.nix
  ];
}
