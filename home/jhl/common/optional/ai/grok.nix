{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
#############################################################
#
#  Grok Build -- xAI's coding agent (https://docs.grok.com/build)
#
#  The app is the grok-build-app cask in hosts/darwin/jhlsMacBookPro.
#
#  Skills need nothing here: Grok reads ~/.agents/skills, which
#  ../../core/skills.nix fills.
#
#  Global rules: ~/.grok/AGENTS.md, the same nix-secrets file omp gets from
#  ../../core/agent-instructions.nix.
#
#  MCP servers: omp.mcpServers (set by ./omp.nix and e.g. ./blender-mcp.nix;
#  import ./omp.nix with this file) is merged into [mcp_servers] of
#  ~/.grok/config.toml by name. Grok writes that file itself (/settings,
#  `grok mcp add`), so it is not linked from the store; entries added there by
#  hand survive. The names nix wrote last are kept in
#  $XDG_STATE_HOME/grok-nix/mcp-servers.json; a name dropped here is removed on
#  the next switch.
#
#############################################################
let
  configPath = "${config.home.homeDirectory}/.grok/config.toml";
  statePath = "${config.xdg.stateHome}/grok-nix/mcp-servers.json";

  # Grok tells transports apart by `url` vs `command`; it has no `type` key.
  servers = lib.mapAttrs (_: s: removeAttrs s ["type"]) config.omp.mcpServers;

  python = pkgs.python3.withPackages (ps: [ps.tomlkit]);

  mergeMcp = pkgs.writeText "merge-grok-mcp.py" ''
    import json, os, sys, tempfile
    import tomlkit

    path, state_path, servers = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])

    def write(p, text):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(p), prefix=".tmp.")
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp, p)

    try:
        with open(path, encoding="utf-8") as f:
            doc = tomlkit.parse(f.read())
    except FileNotFoundError:
        doc = tomlkit.document()
    try:
        with open(state_path, encoding="utf-8") as f:
            previous = set(json.load(f))
    except FileNotFoundError:
        previous = set()

    table = doc.setdefault("mcp_servers", tomlkit.table())
    for name in [n for n in table if n in previous and n not in servers]:
        del table[name]
    for name, server in servers.items():
        table[name] = server

    write(path, tomlkit.dumps(doc))
    write(state_path, json.dumps(sorted(servers)))
  '';
in {
  home.file.".grok/AGENTS.md".source = "${inputs.nix-secrets}/agents/AGENTS.md";

  home.activation.grokMcpServers = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [[ -v DRY_RUN ]]; then
      echo "grok.nix: would merge MCP servers into ${configPath}"
    elif ! ${python}/bin/python3 -I ${mergeMcp} \
      ${lib.escapeShellArg configPath} \
      ${lib.escapeShellArg statePath} \
      ${lib.escapeShellArg (builtins.toJSON servers)}; then
      echo "grok.nix: MCP merge failed, left ${configPath} untouched" >&2
    fi
  '';
}
