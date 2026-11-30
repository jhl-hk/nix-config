{
  config,
  lib,
  pkgs,
  ...
}:
#############################################################
#
#  opencode -- terminal AI coding agent
#
#  Generates ~/.config/opencode/opencode.json from config.llm.providers
#  (modules/home/llm.nix). The key is read at runtime from the provider's
#  envVar, exported by home/jhl/common/core/llm.nix.
#  cli.json and service.json in the same directory stay unmanaged.
#
#############################################################
let
  active = lib.filterAttrs (_: p: p.models != []) config.llm.providers;
  dflt = config.llm.defaultProvider;
  hasDefault = active ? ${dflt} && active.${dflt}.defaultModel != "";

  mkProvider = name: p: {
    npm = "@ai-sdk/openai-compatible";
    inherit name;
    options = {
      baseURL = p.apiUrl;
      apiKey = "{env:${p.envVar}}";
    };
    models = lib.genAttrs p.models (id: {
      name = id;
      limit = {
        context = p.maxTokens;
        output = p.maxOutputTokens;
      };
    });
  };
in {
  home.packages = [pkgs.unstable.opencode];

  xdg.configFile."opencode/opencode.json".text = builtins.toJSON ({
      "$schema" = "https://opencode.ai/config.json";
      provider = lib.mapAttrs mkProvider active;
    }
    // lib.optionalAttrs hasDefault {
      model = "${dflt}/${active.${dflt}.defaultModel}";
    });
}
