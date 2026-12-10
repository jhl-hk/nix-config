# nix-config

jhl's nix-darwin + NixOS + home-manager flake. Five machines, one user (`jhl`):

| Lane | Host directory | Flake output | Machines |
|---|---|---|---|
| nix-darwin | `hosts/darwin/` | `darwinConfigurations.<Host>` | `jhlsMacBookPro`, `jhlsMacBookAir`, `SeandeMac-Studio` |
| standalone home-manager | `hosts/home/` | `homeConfigurations.jhl@<Host>` | `jhlsRogZephyrus`, `jhlsTokyoDesktop` |
| NixOS | `hosts/nixos/` | `nixosConfigurations.<Host>` | none |

The standalone lane is nix running on top of a distro that owns the system. It has a home configuration and **no system configuration**: no `hosts/common/core`, no `hosts/common/optional`, no `environment.systemPackages`. Root-level concerns stay with the distro's package manager. Secrets come from home-manager sops (`home/jhl/common/optional/sops/standalone.nix`). `jhlsRogZephyrus` and `jhlsTokyoDesktop` live here.

The NixOS lane has no machines. A host added there gets the full system lane (`hosts/common/core/nixos.nix`, `hosts/common/optional/nixos/`) and is deployed with `just deploy HOST`.

Private data lives in the sibling [`../nix-secrets`](https://github.com/jhl-hk/nix-secrets) (private) and is pulled in as a flake input.

## Layout

```
.
├── flake.nix              # host auto-discovery, overlays, packages, checks, devShells
├── lib/                   # lib.custom: relativeToRoot / scanPaths
├── modules/               # reusable option-providing modules, all auto-imported by scanPaths
│   ├── common/            #   system scope + evalHostSpec only -- host-spec.nix lives here
│   ├── home/              #   home-manager scope
│   └── hosts/{common,nixos,darwin}/
├── overlays/              # additions / customLib / modifications / unstable
├── pkgs/common/           # home-grown packages, auto-discovered by packagesFromDirectoryRecursive
├── hosts/
│   ├── common/
│   │   ├── core/          # what every machine gets, including the hostSpec population point
│   │   ├── users/jhl/     # system-level user + home-manager wiring
│   │   └── optional/      # ★ never auto-imported; a host names what it wants
│   ├── darwin/<HostName>/ # one Mac per directory, auto-discovered
│   ├── home/<HostName>/   # one standalone home-manager machine per directory;
│   │                      #   hostSpec only, not a NixOS module
│   └── nixos/<HostName>/  # one NixOS machine per directory, auto-discovered
└── home/jhl/
    ├── common/core/       # the baseline wanted everywhere
    ├── common/optional/   # picked per machine
    └── <HostName>.nix     # each machine's order ticket
```

## Three composition lanes + one data bus

**Hosts** — drop a directory in `hosts/darwin/<Name>/`, `hosts/nixos/<Name>/` or `hosts/home/<Name>/` and that is a new machine; `flake.nix` discovers it with `readDir`. Host files are thin: set `hostSpec.hostName`, then pick what you need from `hosts/common/optional/`. On the `hosts/home/` lane the file is *only* `hostSpec` — it is evaluated on its own, outside any system module tree, so NixOS options do not exist there.

**Home** — each `(user, machine)` pair maps to `home/jhl/<HostName>.nix`, which imports `common/core` plus a selection of `common/optional`.

**Modules** — files under `modules/**` are auto-imported by `lib.custom.scanPaths`. They only provide `options` and enable nothing. Enabling is the host's job (`<name>.enable = true`).

**The data bus** — `modules/common/host-spec.nix` *declares* the `hostSpec` option tree; `hosts/common/core/host-spec.nix` *populates* it with a single `inherit (inputs.nix-secrets) ...`. After that every module reads `config.hostSpec.<x>` and must **never** touch `inputs.nix-secrets` directly.

Population lives in its own file because both lanes need it and only one has a system scope: the system lanes import it from `hosts/common/core/default.nix`, while `flake.nix` runs it through `lib.custom.evalHostSpec` — a bare `evalModules` over the same schema — for the standalone lane. Keep that file free of `imports` and other options or the standalone lane stops evaluating.

### The single most important rule

`modules/**` **is** auto-imported; `hosts/common/optional/**` **is not**. The former defines capabilities, the latter describes one machine's choices — so opening a host file shows you everything that machine runs.

## Common commands

```bash
just                # list every recipe
just rebuild        # rebuild and switch this machine (runs update-nix-secrets before and check-sops after)
just build          # build without switching
just deploy HOST    # switch a remote NixOS host (evaluate here, build and activate there)
just rebuild-trace  # switch with --show-trace, for debugging evaluation errors
just check          # nix flake check --all-systems; really builds every machine
just diff           # git diff, excluding flake.lock
just update         # update flake inputs, and brew on macOS
just fmt            # format with alejandra
just check-beta     # what the activation-time seed check decides about masApps (macOS only)
just clean          # clean up old generations

nix develop         # dev shell: sops / age / ssh-to-age / just / gum / alejandra / deadnix / jq / yq-go
```

Secrets:

```bash
just sops-edit shared    # edit ../nix-secrets/secrets/shared.yaml (creates the dir, checks the age key)
just rekey               # after editing .sops.yaml, re-encrypt every ciphertext for the current recipients
just update-nix-secrets  # pull nix-secrets and re-lock it
just check-sops          # assert every secret this machine declares landed in /run/secrets (runs after rebuild)
just verify-sops         # end-to-end canary self-check, see below
```

`check-sops`, `verify-sops` and `check-beta` are macOS-only and skip on Linux. On the standalone lane, check secrets with `systemctl --user status sops-nix`.

The justfile exports `NIX_CONFIG = "extra-experimental-features = nix-command flakes"` to every recipe, so `just` works on a machine that has not switched yet — the config that enables flakes is itself something a rebuild produces. It appends rather than replaces, and is a no-op once a machine has switched.

**There is no CI.** No `.github/`, no GitHub Actions. `just check` is the gate before pushing, run locally.

### `scripts/rebuild.sh`

`rebuild` / `build` / `rebuild-trace` all go through `scripts/rebuild.sh [switch|build] [--trace] [HOSTNAME]`, adapted from [ChanningHe/nix-config](https://github.com/ChanningHe/nix-config). It:

- **Picks the lane.** macOS resolves `hosts/darwin/<Host>` and activates with `darwin-rebuild`; Linux with `/etc/NIXOS` resolves `hosts/nixos/<Host>` and activates with `nixos-rebuild`; other Linux resolves `hosts/home/<Host>` and activates with `home-manager switch --flake .#<user>@<Host>`. Host detection uses `uname -n`, not `hostname` (Arch does not ship `hostname`).
- **Bootstraps a machine that has never switched.** On a Mac: installs the Xcode command line tools and Homebrew (nix-darwin manages brew but never installs it), and builds `darwin-rebuild` from the flake. On standalone Linux: builds the activation package with `--extra-experimental-features` and runs `./result/activate`. First switch on a new machine is still `just rebuild`.
- **It prefers [`nh`](https://github.com/nix-community/nh).** Same activation, but the build runs under nix-output-monitor and finishes with a package diff of what changed. Installed by `home/jhl/common/core/nh.nix`, which also sets `NH_FLAKE` so a bare `nh darwin switch` / `nh home switch` works from any directory.

The recipes always target the current machine; the script takes a host name if you want another one: `scripts/rebuild.sh build SeandeMac-Studio`.

On the standalone lane the script passes a backup extension (`-b backup`), because a distro-managed machine usually already has a `.zshrc` and activation aborts on the first collision otherwise. That matches `backupFileExtension` on the Darwin lane.

### Verifying the sops pipeline

After changing an age key, the `.sops.yaml` recipients, or upgrading macOS, a one-off canary can verify the whole path end to end. The canary module is deleted once verified; restore it from git history:

```bash
p=hosts/common/optional/darwin/sops-canary.nix
git show "$(git rev-list -n1 HEAD -- "$p")^:$p" > "$p"
```

(`rev-list -n1` finds the last commit that touched the file — the one that deleted it — and `^` takes its parent. Plain `git show HEAD:$p` does not work, because after the deletion HEAD no longer has the file.)

Then follow the three steps at the top of that file (create the ciphertext → import → rebuild). `just verify-sops` checks four things: the raw secret's value, whether the `sops.templates` placeholder was really substituted, the target's permissions, and a `launchctl kickstart` re-run proving the **boot path** works too. When done, remove the import, the canary in `shared.yaml`, and the module itself.

`just verify-sops` checks its preconditions first and tells you exactly which step is missing rather than dumping a wall of red crosses at you.

## Where to add things

| What you want to add | Where it goes |
|---|---|
| A system package every Mac and NixOS host needs | `environment.systemPackages` in `hosts/common/core/default.nix` |
| A system package every Mac needs | `environment.systemPackages` in `hosts/common/core/darwin.nix` |
| A feature some machines want, with no parameters | `hosts/common/optional/{darwin,nixos,common}/<name>.nix`, then name it in the host's `imports` |
| A feature with parameters and an `enable` switch | `modules/hosts/darwin/<name>/default.nix` (auto-imported) |
| A Homebrew brew/cask/masApp | `hosts/common/core/darwin/apps.nix` (fleet-wide) or an optional file (some machines) |
| A dotfile wanted everywhere | `home/jhl/common/core/<name>.nix` + add it to the imports in the sibling `default.nix` |
| A dotfile that only holds on macOS | `home/jhl/common/core/darwin/<name>.nix`, or `common/core/darwin.nix` for a one-liner |
| A dotfile that only holds on Linux | `home/jhl/common/core/linux.nix` |
| A dotfile switched per machine | `home/jhl/common/optional/<category>/<name>.nix`, named in `home/jhl/<Host>.nix` |
| A brand new Mac | `hosts/darwin/<Host>/default.nix` + `home/jhl/<Host>.nix` |
| A brand new non-NixOS Linux box | `hosts/home/<Host>/default.nix` (hostSpec only) + `home/jhl/<Host>.nix` |
| A brand new NixOS machine | `hosts/nixos/<Host>/{default,hardware-configuration}.nix` + `home/jhl/<Host>.nix` |
| A package not in nixpkgs | `pkgs/common/<name>/package.nix` (auto-discovered) |
| An override of a nixpkgs package | `modifications` in `overlays/default.nix`; for a newer version prefer `pkgs.unstable.<x>` |

Full templates and edge cases are in `skills/nix-config/references/recipes.md`.

## Traps you have to know about

- **`system.stateVersion` has a different type per platform**: nix-darwin wants an integer (`6`), NixOS wants a string (`"26.05"`). Mixing them up is a type error at evaluation time. It pins migration logic, not the running version — do not touch it without reading the release notes. The standalone lane has no `system.stateVersion` at all; its equivalent is `home.stateVersion`, a string, set once in `home/jhl/common/core/default.nix`.
- **Files under `home/jhl/common/core/` reach Linux.** `/opt/homebrew`, `/etc/profiles/per-user`, `launchd.agents` and `targets.darwin.*` belong in `common/core/darwin.nix` or `common/core/darwin/`. The non-Darwin sibling is `linux.nix`, not `nixos.nix`, because it is loaded on standalone machines with no NixOS underneath them.
- **`hosts/home/<Host>/default.nix` is not a module.** It is evaluated on its own by `lib.custom.evalHostSpec` against `modules/common/host-spec.nix` — so `imports`, `environment.systemPackages` and every other NixOS option are unknown options there. Only `hostSpec` exists. The same constraint applies to `hosts/common/core/host-spec.nix`, which both lanes evaluate.
- **`lib.custom.relativeToRoot` takes a string, not a path literal**. `relativeToRoot "hosts/common/core"` is correct; `relativeToRoot ./hosts/common/core` is not.
- **`environment.systemPath` must use `lib.mkOrder 1100`**. nix-darwin defines the nix paths at default order 1000 and the `/usr/bin` set at 1200; a plain definition drifts with module order, which can put Homebrew's paths ahead of nix or behind `/usr/bin`.
- **Never pass `lib` in home-manager's `extraSpecialArgs`**. HM builds its module `lib` by running `stdlib-extended` over the lib it was handed; a lib in `extraSpecialArgs` replaces that *result*, `lib.hm` disappears, and a pile of modules break. Pass it through the argument HM extends instead: `specialArgs.lib` on the system lanes (nix-darwin forwards it), and the top-level `lib` argument of `homeManagerConfiguration` on the standalone lane. **`pkgs.lib` will not do** — the `customLib` overlay adds `custom` with `//`, outside lib's fixpoint, and `.extend` rebuilds from that fixpoint and drops it, so `lib.custom.relativeToRoot` fails with `attribute 'custom' missing`.
- **sops's two delivery paths differ in visibility**. On `switch` it goes through `postActivation` (`activate` runs with `set -e`, so a decryption failure **aborts the switch with an error**); at boot it goes through `launchd.daemons.sops-install-secrets`, whose output only reaches the launchd log.
- **What `sops.templates.<x>.path` lands is a symlink**, pointing at `/run/secrets/rendered/<name>`, while `/run/secrets` is itself `→ /run/secrets.d/N` (generation-numbered, switched atomically at activation). Three consequences: `owner`/`mode` apply to the **target** (use `stat -L` to check permissions); `/run` is volatile and rebuilt by launchd after a reboot, so until that finishes it is a dangling link; and **any command that writes to that path** (`npm login`, `npm config set`) writes through the symlink into `/run/secrets/rendered/`, where the next activation wipes it — to change a value, change the source YAML.
- **The order of adding a secret cannot be reversed**: create and push the ciphertext in `nix-secrets` first, then import the consuming module on the host. The other way round fails during evaluation (`opening file ... No such file or directory`), because `validateSopsFiles` checks for the file at evaluation time.
- **Removing the last secret leaves orphans.** Once both `sops.secrets` and `sops.templates` are empty, the sops-nix module disappears from the system entirely — along with its cleanup code. Three things are left unattended: the `~/<template path>` symlink, `/run/secrets` → `/run/secrets.d/N`, and **`/run/secrets.d/age-keys.txt` (the cleartext copy of the age private key that sops-nix made)**. To clean up:

  ```bash
  rm ~/<template path>
  sudo rm -rf /run/secrets /run/secrets.d
  sudo hdiutil detach /dev/diskN
  sudo rmdir /run/secrets.d
  ```

  `/run/secrets.d` is a 64 MiB **HFS RAM disk** (`mount | grep secrets.d` shows the device number), so `rm -rf` empties it but cannot remove the mount point itself, reporting `Resource busy` — deleting the contents is enough for safety, the rest just reclaims memory. macOS clears `/run` on reboot, but do not rely on that.
- **`onActivation.cleanup = "zap"`**: any Homebrew package not declared in `apps.nix` is uninstalled on the next switch. Anything from a manual `brew install` is temporary.
- **Always push changes to nix-secrets.** It is a locked remote input, so local edits are invisible to the flake. `just rebuild` runs `update-nix-secrets` for you, but pushing is on you.
- **The standalone lane decrypts as the user.** `home/jhl/common/optional/sops/standalone.nix` uses home-manager sops-nix: secrets land under `$XDG_RUNTIME_DIR` and `~/.config/sops-nix/secrets/`, not `/run/secrets`. Consumers whose defaults point at `/run/secrets/...` must be repointed there with `lib.mkForce`. Never import it on a Mac or NixOS host.
- **On the standalone lane, `~/.config/nix/nix.conf` is written by this repo** (via `home/jhl/common/optional/nix/standalone.nix`), because the distro owns `/etc/nix`. Do not import that file on a Mac: there the same file would silently outrank the `nix.conf` nix-darwin generates. Note also that the flake's `nixConfig` substituters are refused for an untrusted user (`warning: ignoring untrusted substituter`). The fix goes in the root-owned `/etc/nix/nix.conf`, outside this repo. Preferred: trust only the cache, then `sudo systemctl restart nix-daemon`:

  ```
  extra-substituters = https://nix-community.cachix.org
  extra-trusted-public-keys = nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=
  ```

  The alternative, `trusted-users = root jhl`, silences every warning but makes `jhl` root-equivalent to the daemon.

## References

- Design lineage: [EmergentMind/nix-config](https://github.com/EmergentMind/nix-config)
- [nix-darwin manual](https://daiderd.com/nix-darwin/manual/index.html) · [home-manager manual](https://nix-community.github.io/home-manager/) · [NixOS Options](https://search.nixos.org/options)
