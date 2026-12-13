{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
#############################################################
#
#  Antigravity CLI (agy), configured like omp
#
#  The binary is the antigravity-cli cask in
#  hosts/common/optional/darwin/antigravity.nix -- keep the pair.
#  Import next to ./omp.nix: the MCP list is config.omp.mcpServers.
#
#    AGENTS.md    ~/.gemini/config/rules/AGENTS.md, same file as omp's.
#    Skills       ~/.gemini/config/skills.json points at ~/.agents/skills.
#                 agy rejects `~` there; the path must be absolute.
#    MCP servers  merged into ~/.gemini/config/mcp_config.json by name.
#                 agy writes that file too. Names nix wrote last are kept in
#                 $XDG_STATE_HOME/agy-nix/mcp-servers.json; a name dropped
#                 here is removed on the next switch.
#    WakaTime     antigravity-wakatime plugin, `agy plugin install`ed once per
#                 store path. It downloads its own wakatime-cli to ~/.wakatime;
#                 the key still comes from ~/.wakatime.cfg.
#
#############################################################
let
  agyBin = "/opt/homebrew/bin/agy";
  home = config.home.homeDirectory;
  mcpJsonPath = "${home}/.gemini/config/mcp_config.json";
  mcpStatePath = "${config.xdg.stateHome}/agy-nix/mcp-servers.json";

  # agy's key for a remote server is serverUrl.
  toAgy = s:
    if s ? url
    then {serverUrl = s.url;}
    else removeAttrs s ["type"];

  mergeMcp = pkgs.writeText "merge-agy-mcp.py" ''
    import json, os, sys, tempfile

    path, state_path, servers = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])

    def read_json(p, default):
        try:
            with open(p, encoding="utf-8") as f:
                text = f.read()
        except FileNotFoundError:
            return default
        return json.loads(text) if text.strip() else default

    def write_json(p, value):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(p), prefix=".tmp.")
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(value, f, indent=2)
        os.replace(tmp, p)

    data = read_json(path, {})
    previous = set(read_json(state_path, []))
    kept = {
        name: server for name, server in (data.get("mcpServers") or {}).items()
        if name in servers or name not in previous
    }
    data["mcpServers"] = {**kept, **servers}

    write_json(path, data)
    write_json(state_path, sorted(servers))
  '';

  # The Dock/launchd environment has no node on PATH; seed NODE_BIN so the
  # hook does not exit 127. An exported NODE_BIN still wins.
  wakatimePlugin =
    pkgs.runCommand "antigravity-cli-wakatime" {
      src = inputs.wakatime-antigravity;
    } ''
      cp -r "$src" "$out"
      chmod -R u+w "$out"
      substituteInPlace "$out/scripts/run" \
        --replace-fail 'if [ -n "''${NODE_BIN:-}" ]' ': "''${NODE_BIN:=${pkgs.nodejs}/bin/node}"; if [ -n "''${NODE_BIN:-}" ]'
    '';
in {
  home.file = {
    ".gemini/config/rules/AGENTS.md".source = "${inputs.nix-secrets}/agents/AGENTS.md";
    ".gemini/config/skills.json".source = (pkgs.formats.json {}).generate "agy-skills.json" {
      entries = [{path = "${home}/.agents/skills";}];
    };
  };

  home.activation.agyMcpServers = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [[ -v DRY_RUN ]]; then
      echo "antigravity.nix: would merge MCP servers into ${mcpJsonPath}"
    elif ! ${pkgs.python3}/bin/python3 -I ${mergeMcp} \
      ${lib.escapeShellArg mcpJsonPath} \
      ${lib.escapeShellArg mcpStatePath} \
      ${lib.escapeShellArg (builtins.toJSON (lib.mapAttrs (_: toAgy) config.omp.mcpServers))}; then
      echo "antigravity.nix: MCP merge failed, left ${mcpJsonPath} untouched" >&2
    fi
  '';

  # Reinstalls only when the store path changes or the install is gone.
  # Delete the stamp to force a reinstall.
  home.activation.agyWakatime = lib.hm.dag.entryAfter ["writeBoundary"] ''
    src="${wakatimePlugin}"
    stamp="${config.xdg.stateHome}/agy-nix/wakatime.nixsrc"
    installed="${home}/.gemini/config/plugins/antigravity-cli-wakatime/plugin.json"

    if [[ -v DRY_RUN ]]; then
      echo "antigravity.nix: would install antigravity-cli-wakatime from $src"
    elif [ ! -x ${agyBin} ]; then
      echo "antigravity.nix: ${agyBin} is not installed, skipping wakatime" >&2
    elif [ "$(cat "$stamp" 2>/dev/null)" = "$src" ] && [ -f "$installed" ]; then
      :
    elif ${agyBin} plugin install "$src" >/dev/null 2>&1; then
      mkdir -p "$(dirname "$stamp")"
      echo "$src" > "$stamp"
      echo "antigravity.nix: installed antigravity-cli-wakatime"
    else
      echo "antigravity.nix: 'agy plugin install' failed, wakatime not installed" >&2
    fi
  '';
}
