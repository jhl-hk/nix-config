{...}:
#############################################################
#
#  Desktop applications -- GUI casks and Mac App Store titles
#
#  Split out of hosts/common/core/darwin/apps.nix so a machine can be a
#  headless-ish development box without dragging in fifty GUI apps. Imported
#  by jhlsMacBookPro and SeandeMac-Studio; deliberately not by
#  jhlsMacBookAir.
#
#  WARNING: onActivation.cleanup = "zap" means dropping this import from a
#     host **uninstalls** every app below on the next switch. That is the
#     intended behaviour, but it is not a dry run -- an app holding local
#     state you care about should be backed up first.
#
#  masApps needs an Apple ID signed in (`mas signin your@email.com`) and is
#  skipped automatically on seed builds -- modules/hosts/darwin/homebrew/mas.nix
#  installs these outside brew bundle and checks sw_vers first. `mas` itself
#  stays in core, so the CLI is available even where no App Store titles are
#  declared -- move it here too if that ever looks like waste.
#
#  The JetBrains IDEs used to be in the lists below and are now their own
#  optional, hosts/common/optional/darwin/jetbrains.nix, imported by no
#  host. Add them back there, not here, so a machine can decline them.
#
#############################################################
{
  darwinHomebrew = {
    # NotchNotch, below. Its omp and agent plugins are linked by
    # home/jhl/common/optional/ai/omp.nix.
    taps = [
      {
        name = "JianyueLab/tap";
        trusted = true;
      }
    ];

    casks = [
      # Fonts
      "font-maple-mono" # Maple Mono Font
      "font-source-han-sans-vf"

      "claude"

      # Development Tools
      "1password"
      "etcher"
      "rustdesk"
      "stats" # System status monitor
      "sublime-text" # Text editor
      "wireshark-app"
      "winbox" # Router management
      "yubico-authenticator" # YubiKey authenticator
      "wakatime"

      # Editors
      # Office apps one by one: the microsoft-office suite cask always
      # installs OneNote too, with no way to leave it out.
      "microsoft-word"
      "microsoft-excel"
      "microsoft-powerpoint"
      "microsoft-outlook"
      "typora" # Markdown editor
      "zed" # Code editor
      "mactex"
      "dbeaver-community"

      # Communication
      "discord"
      "element" # Matrix client
      "qq"
      "telegram"
      "wechat"
      "zoom"
      "wechatwork"
      "thunderbird" # Mail client

      # Browsers
      "google-chrome"

      # Media & games
      "spotify"

      # AI
      "chatgpt"
      "grok-bot"
      "grammarly-desktop"

      "notion" # Documentation

      "jianyuelab/tap/notchnotch" # Notch panel; `brew upgrade` (sysup) keeps it current
    ];

    # Requires signing in to an Apple ID first: mas signin your@email.com
    # Install-only, and skipped on seed builds: see
    # modules/hosts/darwin/homebrew/mas.nix. Deleting a line here does not
    # uninstall the app.
    masApps = {
      # "Yubico Authenticator" = 1497506650;  # YubiKey Auth App
      "Xcode" = 497799835;
      "Line" = 539883307;
      "Texifier - LaTeX Editor" = 458866234;
      "MoneyWiz 2026 Personal Finance" = 1511185140;
      "Flighty" = 1358823008; # Flight tracker
    };
  };
}
