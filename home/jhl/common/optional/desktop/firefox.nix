{lib, ...}:
#############################################################
#
#  Firefox -- enterprise policies only
#
#  Firefox comes from the brew cask in
#  hosts/common/optional/darwin/firefox.nix, so package = null.
#  No profiles: policies land in the org.mozilla.firefox defaults domain and
#  apply to whatever profile Firefox opens. Preferences are defaults, so the
#  UI can still change them.
#
#############################################################
let
  amo = slug: "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
  ext = slug: extra:
    {
      installation_mode = "normal_installed";
      install_url = amo slug;
    }
    // extra;
  biscuit = "{9e0d0c26-e659-4f2d-bbeb-25b86baae860}";
  pref = value: {
    Value = value;
    Status = "default";
  };
in {
  programs.firefox = {
    enable = true;
    package = null;
    policies = {
      ExtensionSettings = {
        "uBlock0@raymondhill.net" = ext "ublock-origin" {default_area = "navbar";};
        "{d634138d-c276-4fc8-924b-40a0ea21d284}" = ext "1password-x-password-manager" {default_area = "navbar";};
        "wappalyzer@crunchlabz.com" = ext "wappalyzer" {default_area = "navbar";};
        "firefox@tampermonkey.net" = ext "tampermonkey" {};
        ${biscuit} = ext "biscuit-mojas84" {};
      };

      SearchEngines.Default = "DuckDuckGo";

      Preferences = lib.mapAttrs (_: pref) {
        "sidebar.verticalTabs" = true;
        "sidebar.main.tools" = "aichat,syncedtabs,history,bookmarks,opentabs,passwords";
        "browser.newtabpage.enabled" = false;
        "browser.toolbars.bookmarks.visibility" = "never";
        "browser.ml.chat.provider" = "https://claude.ai/new";
        "browser.translations.neverTranslateLanguages" = "zh-Hans";
        "signon.rememberSignons" = false;
        "network.dns.disablePrefetch" = true;
        "network.prefetch-next" = false;
        "network.http.speculative-parallel-limit" = 0;
        "media.peerconnection.ice.proxy_only_if_behind_proxy" = true;
        "extensions.activeThemeID" = biscuit;
      };
    };
  };
}
