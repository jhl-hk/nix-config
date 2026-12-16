{
  config,
  lib,
  ...
}:
#############################################################
#
#  jhlsMacBookPro -- MacBook Pro
#
#  This machine has a YubiKey 5C Nano plugged in ("ykmini"), so its primary
#  SSH key differs -- see sshKeys.primary in home/jhl/jhlsMacBookPro.nix.
#
#############################################################
{
  imports = map lib.custom.relativeToRoot [
    "hosts/common/optional/darwin/desktop.nix"
    "hosts/common/optional/darwin/firefox.nix"
    "hosts/common/optional/darwin/dev-extras.nix"
    "hosts/common/optional/darwin/obs.nix"
    "hosts/common/optional/darwin/omniwm.nix"
    "hosts/common/optional/darwin/blender.nix"
    "hosts/common/optional/darwin/ssh-server.nix"
    # Configured by home/jhl/common/optional/ai/antigravity.nix.
    "hosts/common/optional/darwin/antigravity.nix"
    "hosts/common/optional/common/llm.nix"
    "hosts/common/optional/darwin/cloudflare.nix"
    "hosts/common/optional/darwin/wakatime.nix"
    "hosts/common/optional/darwin/tally.nix"

    # Installs the library only. The `enable -f` that makes it do anything
    # is in home/jhl/common/optional/shell/flyline.nix -- keep the pair.
    "hosts/common/optional/darwin/flyline.nix"
  ];

  hostSpec = {
    hostName = "jhlsMacBookPro";
    isMobile = true;
  };

  # sudo asks for a YubiKey touch first, falling back to Touch ID when the
  # key is absent or untouched. Registration steps are in the header of
  # modules/hosts/darwin/yubikey/default.nix.
  darwinYubikey.enable = true;

  # omniconfig + kubeconfig. Cluster admin happens only on this machine.
  darwinOmni.enable = true;

  darwinHomebrew.casks = ["rex-app" "grok-build-app"];

  # Rex uses the Homebrew agent started by launchd
  # (home/jhl/common/core/darwin/ssh-agent.nix).
  system.defaults.CustomUserPreferences."com.superlogical.rex" = {
    "Workspace.sshAgentChoice" = "custom";
    "Workspace.sshAgentCustomPath" = "/Users/${config.system.primaryUser}/.ssh/ssh-agent.sock";
  };
}
