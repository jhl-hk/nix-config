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

  # Forward the Homebrew agent to Rex terminals on TokyoDesktop (default
  # session). Rex is installed by hosts/darwin/jhlsMacBookPro; the remote side
  # keeps the socket via home/jhl/common/core/linux.nix.
  launchd.agents.rex-forward-ssh-agent = {
    enable = true;
    config = {
      ProgramArguments = [
        "/opt/homebrew/bin/rex"
        "forward"
        "ssh-agent"
        "-S"
        "TokyoDesktop"
        "--agent"
        "/Users/jhl/.ssh/ssh-agent.sock"
      ];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
    };
  };
}
