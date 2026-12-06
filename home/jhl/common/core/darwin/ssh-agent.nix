{
  config,
  lib,
  ...
}:
#############################################################
#
#  SSH Agent (macOS)
#
#  All terminals share a single ssh-agent instance, with keys loaded on demand.
#  Uses Homebrew's OpenSSH (which has YubiKey sk support), not the system one.
#
#  Split out of ssh.nix: this whole section is /opt/homebrew paths and only
#  holds on macOS.
#
#############################################################
let
  keys = config.sshKeys.order;

  # Build a **single line** before interpolating. A multi-line interpolation
  # wrecks the indentation of the whole zsh block: Nix de-indents '' strings by
  # the minimum indentation across all lines, and a line starting with ${...}
  # at column 0 makes that minimum 0, so nothing is stripped and the generated
  # .zshrc carries the source's 4-space indentation throughout.
  keyList = lib.concatMapStringsSep " " (k: ''"$HOME/.ssh/${k}"'') keys;
in {
  home.sessionVariables = {
    SSH_ASKPASS = "/opt/homebrew/bin/ssh-askpass";
    DISPLAY = ":0";
  };

  # Start the Homebrew agent at login and point launchd's SSH_AUTH_SOCK at it,
  # so GUI apps (Rex, editors) use it instead of Apple's agent, which cannot
  # sign with security keys. All configured keys are loaded at start: GUI apps
  # never run _ssh_prepare, and AddKeysToAgent adds only the key that
  # authenticated. A key file missing at login (/run/secrets not yet written)
  # is skipped; _ssh_prepare adds it later.
  launchd.agents.ssh-agent = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''sock="$HOME/.ssh/ssh-agent.sock"; rm -f "$sock"; /bin/launchctl setenv SSH_AUTH_SOCK "$sock"; /opt/homebrew/bin/ssh-agent -D -a "$sock" & pid=$!; trap 'kill $pid; exit' TERM INT; while [ ! -S "$sock" ]; do sleep 0.1; done; for k in ${keyList}; do [ -f "$k" ] && SSH_AUTH_SOCK="$sock" /opt/homebrew/bin/ssh-add "$k" </dev/null; done; wait $pid''
      ];
      # The agent shows the touch prompt only with both set in its own env.
      EnvironmentVariables = {
        inherit (config.home.sessionVariables) SSH_ASKPASS DISPLAY;
      };
      RunAtLoad = true;
      KeepAlive = true;
    };
  };

  programs.zsh.initContent = lib.mkAfter ''
    export PATH="$HOME/.local/bin:$PATH"

    # ===== SSH Agent Management - Performance Optimized =====

    NIX_SSH_ADD="/opt/homebrew/bin/ssh-add"
    NIX_SSH_AGENT="/opt/homebrew/bin/ssh-agent"

    # Fixed socket path: survives restarts and is reachable by root too
    NIX_SSH_SOCK="$HOME/.ssh/ssh-agent.sock"

    _ssh_agent_start() {
      SSH_AUTH_SOCK="$NIX_SSH_SOCK"
      export SSH_AUTH_SOCK

      if [ -S "$SSH_AUTH_SOCK" ]; then
        # `ssh-add -l` exits 2 only when it cannot reach the agent; a live
        # agent with no keys loaded exits 1. Testing only for success would
        # treat a live-but-empty agent as dead, killing the socket and starting
        # a new agent for every new shell. Hence the != 2 test.
        $NIX_SSH_ADD -l >/dev/null 2>&1
        if [ $? -ne 2 ]; then
          return 0
        fi
      fi

      [ -e "$SSH_AUTH_SOCK" ] && rm -f "$SSH_AUTH_SOCK"

      $NIX_SSH_AGENT -a "$SSH_AUTH_SOCK" -s >/dev/null
      chmod 600 "$SSH_AUTH_SOCK"
    }

    # Lazy key loading: add each configured key the agent does not hold yet.
    # Called by the ssh function in ../vim.nix. Checked per key, not "agent
    # has any key": AddKeysToAgent (../ssh.nix) adds only the key that
    # authenticated, so a bare non-empty test would leave the rest unloaded
    # and unforwarded.
    _ssh_prepare() {
      local loaded fp
      loaded="$($NIX_SSH_ADD -l 2>/dev/null)"

      local keys=( ${keyList} )

      for key in "''${keys[@]}"; do
        [ -f "$key" ] || continue
        fp="$(ssh-keygen -lf "$key.pub" 2>/dev/null | awk '{print $2}')"
        [ -n "$fp" ] && [[ "$loaded" == *"$fp"* ]] && continue
        $NIX_SSH_ADD "$key" 2>/dev/null
      done
    }

    # `ssh -A` into this Mac arrives with SSH_AUTH_SOCK already pointing at the
    # socket sshd made for the forwarded agent. Claiming the fixed path here
    # would swap a populated agent for a local empty one, and onward auth from
    # this host then fails with "The agent has no identities" -- forwarding
    # itself is fine, the variable was just being overwritten.
    #
    # The three tests are the three ways there is nothing to adopt: not an ssh
    # session at all; an ssh session the client opened without -A, where sshd
    # leaves SSH_AUTH_SOCK unset; or a nested shell that already picked up the
    # local agent, which still wants the liveness check below.
    if [ -z "$SSH_CONNECTION" ] || [ ! -S "$SSH_AUTH_SOCK" ] || [ "$SSH_AUTH_SOCK" = "$NIX_SSH_SOCK" ]; then
      _ssh_agent_start
    fi

    alias ssh-list="$NIX_SSH_ADD -l"
    alias ssh-clear="$NIX_SSH_ADD -D"
  '';
}
