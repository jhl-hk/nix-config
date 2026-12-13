{pkgs, ...}:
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
    # Needs hosts/common/optional/darwin/antigravity.nix on the system side.
    ./common/optional/ai/antigravity.nix
    # Grok Build: the grok-build-app cask in hosts/darwin/jhlsMacBookPro.
    ./common/optional/ai/grok.nix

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

  # Forward the Homebrew agent to Rex terminals on TokyoDesktop, in every
  # session. `rex forward ssh-agent` covers one session; terminals in a session
  # without a forward fall back to TokyoDesktop's local agent. The script
  # forwards to the existing sessions, then follows `rex events`: a forward per
  # session_created, stopped on session_destroyed. When the event stream ends
  # (server unreachable) it exits and launchd restarts it. Rex is installed by
  # hosts/darwin/jhlsMacBookPro; the remote side keeps the socket via
  # home/jhl/common/core/linux.nix.
  launchd.agents.rex-forward-ssh-agent = let
    jq = "${pkgs.jq}/bin/jq";
    forwardAll = pkgs.writeShellScript "rex-forward-ssh-agent" ''
      rex=/opt/homebrew/bin/rex
      server=TokyoDesktop
      agent="$HOME/.ssh/ssh-agent.sock"
      declare -A pids

      forward() {
        [ -n "''${pids[$1]-}" ] && kill -0 "''${pids[$1]}" 2>/dev/null && return
        (
          trap 'kill $child 2>/dev/null; exit' TERM
          while :; do
            "$rex" forward ssh-agent -S "$server" -s "$1" --agent "$agent" &
            child=$!
            wait "$child"
            sleep 5
          done
        ) &
        pids[$1]=$!
      }

      trap 'kill $(jobs -p) 2>/dev/null' EXIT
      trap 'exit 1' TERM INT

      # Subscribe before listing, so a session created in between is not missed.
      coproc events { exec "$rex" events -S "$server" --json; }
      for id in $("$rex" session ls -S "$server" --json | ${jq} -r '.sessions[].session_id'); do
        forward "$id"
      done

      while read -r line <&"''${events[0]}"; do
        read -r type id < <(${jq} -r '[.type, .payload.session.session_id // .payload.session_id // ""] | @tsv' <<<"$line")
        case "$type" in
          session_created) forward "$id" ;;
          session_destroyed)
            if [ -n "''${pids[$id]-}" ]; then
              kill "''${pids[$id]}" 2>/dev/null
              unset "pids[$id]"
            fi
            ;;
        esac
      done
      exit 1
    '';
  in {
    enable = true;
    config = {
      ProgramArguments = ["${forwardAll}"];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
    };
  };
}
