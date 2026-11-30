{...}:
#############################################################
#
#  home: jhl @ jhlsMacBookPro
#
#  This machine's order ticket: core is the baseline wanted everywhere,
#  optional is what this machine additionally wants.
#
#############################################################
{
  imports = [
    ./common/core
    ./common/optional/editors/zed.nix
    ./common/optional/editors/typora.nix
    ./common/optional/ai/omp.nix
    # Needs hosts/common/optional/darwin/blender.nix on the system side.
    ./common/optional/ai/blender-mcp.nix

    # Needs hosts/common/optional/darwin/omniwm.nix on the system side.
    ./common/optional/desktop/omniwm.nix
    # Needs hosts/common/optional/darwin/firefox.nix on the system side.
    ./common/optional/desktop/firefox.nix

    # Bash + flyline. zsh stays the login shell; this only affects `bash`.
    # Needs hosts/common/optional/darwin/flyline.nix on the system side.
    ./common/optional/shell/flyline.nix
  ];

  # Only this machine has a YubiKey 5C Nano plugged in ("ykmini"); the others
  # use the resident sk key.
  sshKeys.primary = "id_ykmini";
  sshKeys.order = ["id_shared" "id_ykmini" "id_ed25519_sk_rk" "id_yk5c"];
}
