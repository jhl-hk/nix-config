{...}:
#############################################################
#
#  home: jhl @ jhlsTokyoDesktop
#
#  nix owns CLI tools and the development environment only.
#  GUI apps, IME, drivers and the system belong to the distro.
#
#  sops runs through home-manager here (./common/optional/sops/standalone.nix).
#  It wires llm, cloudflare, wakatime and the fj (Forgejo CLI) login.
#
#############################################################
{
  imports = [
    ./common/core
    ./common/optional/ai/omp.nix
    ./common/optional/desktop/DankMaterialShell.nix
    ./common/optional/desktop/fcitx5.nix
    ./common/optional/desktop/firefox-dn42.nix
    ./common/optional/desktop/homepod.nix
    ./common/optional/desktop/keymapp.nix
    ./common/optional/desktop/niri.nix
    ./common/optional/editors/zed.nix
    ./common/optional/shell/authorized-keys.nix

    # The distro's nix package owns /etc/nix/nix.conf; flakes are enabled
    # through ~/.config/nix/nix.conf instead.
    ./common/optional/nix/standalone.nix

    # No system sops on this lane; decrypts as the user instead.
    ./common/optional/sops/standalone.nix

    # Omni + kube client configs from sops. Needs the sops import above.
    ./common/optional/k8s/omni.nix
  ];

  # No id_yk5c on this machine.
  sshKeys.extra = ["id_shared"];

  programs.zsh.envExtra = ''
    export PATH="$HOME/.local/bin:$PATH"
  '';
}
