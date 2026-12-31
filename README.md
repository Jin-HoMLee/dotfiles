# dotfiles

<p align="center">
  <a href="https://discord.gg/Wsy2NpnZDu"
    ><img
      alt="Discord"
      src="https://img.shields.io/discord/1439901831038763092?style=flat-square&label=discord"
  /></a>
</p>

Watch the walkthrough: https://youtu.be/5N-okeDdIuI

My personal Mac setup, managed with nix-darwin and home-manager.
One repo, one command, and a fresh Mac ends up configured the same way every time.

For native Windows, see the separate [PowerShell tool inventory and optional setup](windows/README.md).

## Contributing / Using This Repo

These are my personal dotfiles, shared publicly so people can read them, learn from them, and fork them freely.
Feature requests and pull requests are not accepted here, and PRs are auto-closed.
If you find a bug, please open a GitHub Issue using the bug report template.

## What you get

Running the switch builds:

- System settings (dark mode, key repeat, dock, Finder, trackpad)
- Homebrew apps (casks and CLI tools), including Handy, Atomic Vault.app, and its vendor CLI
- Nix user packages (ripgrep, fd, fzf, jq, gh, nodejs, lazygit, Neovim, Hack Nerd Font, Grok CLI, a pinned Pi 1.1.0, and a pinned OpenCode 1.x)
- Shell (zsh, aliases, starship prompt)
- Editor (Neovim config with the rose-pine moon theme)
- Terminal (WezTerm config with the rose-pine moon theme and dimmed unfocused windows)
- Agent configs (Claude, Codex, opencode all share one AGENTS.md)
- Optional Pi theme and local extensions, generic UI settings and model overrides, plus three deliberately pinned third-party Pi packages

## Prerequisites

- Apple Silicon Mac running macOS Sonoma 14 or later. This configuration targets `aarch64-darwin`.
- Intel Macs are not supported by nix-darwin after 26.05; changing the platform alone is not sufficient. The pinned OpenCode binary also targets Apple Silicon.

## Fresh-machine setup

On a brand new Mac, from a bare clone of this repo:

```sh
git clone https://github.com/kunchenguid/dotfiles.git
cd dotfiles
```

Before you run it: review "Make it yours" below.
Change the host label if needed, and read the Homebrew cleanup warning.
`bootstrap.sh` applies the config to your machine. For the later 26.11 migration on the target Mac, complete the [Homebrew removal preview](#validate-without-applying) before switching.

```sh
./bootstrap.sh
```

`bootstrap.sh` does four things, in order:

1. Installs Determinate Nix, if it isn't already installed.
2. Makes `~/.dotfiles` point to this checkout before the first build, because `home.nix` uses that path for config files.
   Both `bootstrap.sh` and `rebuild.sh` create or update a symlink, or use the checkout in place if you cloned directly into `~/.dotfiles`.
   If a different file or directory occupies that path, both scripts stop before switching. Review it and move it aside before retrying.
3. Checks the `user` configured in `flake.nix` against your actual macOS username, and offers to fix it for you if they differ.
4. Runs the first `darwin-rebuild switch`.
   It reads the root nix-darwin GitHub revision from `flake.lock` with Nix before invoking `sudo`, then uses that exact revision. A missing or invalid lock entry stops the script without a branch fallback.

After that, `darwin-rebuild` exists and you're on the normal workflow below.

### Validate without applying

Once Nix is installed (`bootstrap.sh` step 1 handles that), you can check that the config builds without touching your system - handy when you have edited something:

```sh
nix eval --raw .#darwinConfigurations.mac.system
nix build --no-link --no-write-lock-file .#darwinConfigurations.mac.system
```

If you renamed the host label in "Make it yours", substitute your label for `mac` in these commands. A dry run only shows the build plan, not a completed build.

Before a separately approved 26.11 migration switch, on the target Mac set `candidate_commit` to the exact built commit. From its clean checkout, export its Brewfile and use the configured Homebrew prefix:

```sh
test "$(git rev-parse HEAD)" = "$candidate_commit" &&
test -z "$(git status --porcelain)" &&
candidate_brewfile="$(mktemp -t dotfiles-brewfile)" &&
nix eval --raw --no-update-lock-file .#darwinConfigurations.mac.config.homebrew.brewfile > "$candidate_brewfile" &&
prefix="$(nix eval --raw --no-update-lock-file .#darwinConfigurations.mac.config.homebrew.prefix)" &&
HOMEBREW_NO_AUTO_UPDATE=1 "$prefix/bin/brew" bundle cleanup --file="$candidate_brewfile" </dev/null
```

Check that the export and prefix lookup succeed before the preview. Homebrew can print a removal list and exit 1 when noninteractive confirmation is unavailable; review that list before switching. Stop on an actual error or if the preview is unavailable or cannot be reviewed. Do not add `--force`: the preview must not remove anything.

### Optional offline removal report

`perl removal-report.pl` reads one plain-text packet from stdin and writes only
stdout. It does not collect evidence, read a Brewfile, parse command output or
run the preview above. Nothing calls it during setup or activation. It can check
supplied records, not verify their accuracy against a machine. **No result
clears activation.**

Invented example (intentionally exits 1):

```sh
perl removal-report.pl <<'INPUT'
installed b1 t2 ledger tools full normal 2
brew:formula:grove:Fernloom 1 direct weave
brew:formula:grove:Inkvale 2 direct tint
end
target b1 t2 manifest tools full normal 2
brew:formula:grove:Fernloom 1
brew:formula:grove:Inkvale 2
end
preview b1 t2 filtered tools full normal 1
brew:formula:grove:Fernloom keep verified
end
INPUT
```

Only **1 of 2** installed tools is accounted for. Inkvale is unknown, even
though selected and the preview finished normally. An unrelated keep cannot
cover it. With an independent `brew:formula:grove:Inkvale keep verified` row
before the last `end` and preview count `2`, the result is 2 of 2 and zero
proposed removals. Run `bash tests/removal-report.test.sh` for invented cases.

Packet format (one space between fields, no blank lines):

- Each independent set starts with `SET BASELINE REVISION EVIDENCE-SOURCE SCOPE
  full|partial normal|stopped ROWS` and ends with `end`. Use the same baseline,
  target revision and scope throughout. ROWS counts input rows including repeats.
  Supply the installed inventory first, then the selected target, then filtered
  observations. Never fill gaps in one set by copying another.
- `installed`: `ID VERSION direct|dependency|unknown FUNCTION` (lost command or
  purpose). `target`: `ID VERSION` for each selection, not available releases.
  Use `?` for unknown version or function. Each identity occurs once per list.
- `ID` is `brew:formula:SOURCE:NAME`, `brew:app:SOURCE:NAME`,
  `brew:source:SOURCE:NAME` or `nix:package:SOURCE:NAME`. Match canonical names
  exactly; normalize aliases only with independent proof. Ordinary tokens begin
  with an ASCII letter or digit and otherwise allow those plus `_.+@/-`.
- `preview`: `ID ACTION REASON` or `error REASON` for a run-wide error.
  Give explicit `keep`, `add`, `remove`, `upgrade` or `downgrade` observations.
  Use `risk` for a possible loss, `data` for saved-work warnings, `available`
  for availability alone, `cache` and `old-version` for housekeeping, and
  `skip` or `error` with the cause for unresolved checks. Notes alone never
  establish an outcome. A version change requires an explicit action and
  ordered installed and selected versions (same number of dot-separated
  integers, up to nine digits each, no leading zeros). Homebrew upgrades
  conflict with activation's `--no-upgrade`; Nix changes are separate.

An unlisted installed item is at risk, not proof of removal. A target-only
item needs an explicit addition. A missing set, partial coverage, abnormal
finish, error, unmatched observation or unresolved identity leaves findings
visible but withholds final totals and exits nonzero. Exit 0 means only that
the supplied evidence reconciles. Review each proposed loss, including app
data and sources, separately.

## Daily use

Edit the config files in place, then apply. For the later 26.11 migration on the target Mac, first build the candidate and complete the [Homebrew removal preview](#validate-without-applying):

```sh
./rebuild.sh
```

That's it.
No separate build-and-copy step.

### Atomic Vault CLI

`configuration.nix` declares the vendor's `automic-vault/isotopes` tap and
`automic-vault` cask. The cask installs `Atomic Vault.app`; its supported
`install-av-cli.command` installer installs the bundled, signed `av` binary at
`/usr/local/bin/av`. It needs administrator authorization to write that system
path, but performs no interactive Vault enrollment and handles no secret values.

The post-activation check runs after Homebrew and is deliberately fail-closed:
it leaves an existing `/usr/local/bin/av` untouched when it matches the app
byte-for-byte and is root-owned with mode 755, installs it with the vendor
installer only when it is absent, and refuses to replace an unrelated file or
symlink. This keeps a manually installed CLI safe until the declared app CLI
has been verified. The current CLI can be checked without exposing secrets:

```sh
av --version
av doctor
```

On a fresh machine, apply the configuration with `./rebuild.sh`, then launch the
menu-bar app once before using operations that require approval:

```sh
open /Applications/Automic\ Vault.app
```

If an existing CLI differs after an app update, activation stops without
changing it. Review the difference and deliberately run the vendor installer
at `/Applications/Automic Vault.app/Contents/Resources/install-av-cli.command`
before applying again. No credentials or secret values belong in this repo.

## Make it yours

This repo is mine.
If you clone it, review these before you run `bootstrap.sh`:

- **Username**: run `./bootstrap.sh` (it detects your macOS username and offers to set it) OR change the single `user = "kunchen"` line in `flake.nix`.
  Everything else (`configuration.nix`, `home.nix`, home directory paths) is threaded from that one variable.
- **Host label** `"mac"`, in three places: `flake.nix` (the `darwinConfigurations."mac"` name), `rebuild.sh` (the `#mac` at the end of the flake reference), and `bootstrap.sh`'s first-switch command (also `#mac`).
  All three have to match.
- **CPU architecture**: this configuration supports Apple Silicon; see Prerequisites above.

**Git identity:** this config deliberately does not set your git name or email.
Git will stop your first commit and tell you to set them (`git config --global user.name "Your Name"` and `git config --global user.email you@example.com`).
If you'd rather manage that declaratively, add this back to `home.nix` with your own identity:

```nix
programs.git = {
  enable = true;
  settings.user = {
    name = "Your Name";
    email = "you@example.com";
  };
};
```

**Homebrew cleanup warning:** `configuration.nix` sets `homebrew.onActivation.cleanup = "zap"`.
That means every time you switch, Homebrew removes any package or cask on your machine that isn't listed in the `brews` and `casks` arrays in `configuration.nix`.
If you already have Homebrew stuff installed that isn't in that list, the first switch will uninstall it.
Handy, the voice-to-text app, is declared as the official Homebrew `handy` cask so future activations preserve and reproduce it. Read through `brews` and `casks` before you run `bootstrap.sh` or `rebuild.sh` for the first time, and add anything you want to keep.

Stable Infinitary is declared as `infinitary-labs/tap/infinitary`. Homebrew cleanup matches the app by its short name and infers the tap from the full name, so no separate tap entry is needed.
The generated Brewfile requests `trusted: true` for that cask only, not the whole tap. Homebrew can grant trust before fetching, even without reinstalling. This lets future revisions of the cask run code as you.

Forced cleanup replaces saved trust grants with the Brewfile’s set and can drop other permissions. `zap` can delete saved work along with undeclared apps. Before switching, verify the installed source and trust changes, then complete the [Homebrew removal preview](#validate-without-applying) on the same built revision. Stop if `infinitary` or `infinitary-labs/tap` appears for removal, or if any removal or skipped check remains unreviewed.

**About `herdr`:** it's in the `brews` list.
It's a real public Homebrew formula (`brew info herdr` finds it in homebrew-core, no tap needed), so it will install fine.
If you don't use it, just remove it from `brews` in your copy.

**Heads-up:**

- `home/AGENTS.md` is my personal agent policy, and `home.nix` installs it for Claude, Codex, and opencode.
  If you clone this repo, you'd silently inherit my agent instructions - edit or delete `home/AGENTS.md` if you don't want that.
- The `cc` and `co` shell aliases in `home.nix` are high-agency shortcuts: `claude --dangerously-skip-permissions` and `codex --sandbox workspace-write --ask-for-approval never`.
  They're convenient for me, but know what they do before you use them.

## Repo tour

- `flake.nix` - the entry point.
  Wires up nixpkgs, nix-darwin, home-manager, and nix-homebrew, and declares the `mac` machine.
  It also tracks `nixpkgs-unstable` as a narrowly used input: `home.nix` retains its locked Grok package and Pi Node runtime during the 26.11 migration, rather than changing them without compatibility checks.
  That package is unfree, so the unstable instance is imported with the same nixpkgs policy as the rest of the config.
- `configuration.nix` - system-level config: macOS defaults, Homebrew.
- `home.nix` - user-level config: shell, packages, prompt, and the symlinks described below.
- `rebuild.sh` - re-applies the config after the first switch.
  Run this every time you make a change.
- `home/` - the actual config files that get symlinked into place; the sections below explain the shared symlink model and Pi's narrower selective setup.

## How the symlinks work

The files under `home/` are the real files - editing them here is editing your live config, no rebuild needed to see the change in your editor.
`home.nix` uses `mkOutOfStoreSymlink` to point paths like `~/.config/nvim` straight at `home/.config/nvim` in this repo, so the two never drift out of sync.
You only run `./rebuild.sh` when you change something that isn't just a symlinked file, like a package list or a system default.

## Pi

Pi is pinned the same Nix way as OpenCode: the exact `1.1.0` release, fetched
from npm as a content-addressed tarball and built through `buildNpmPackage`.
The published npm artifact is a bundled CLI under `dist/bundle/cli.js` (not a
single self-contained binary like OpenCode), so a vendored `package-lock.json`
(`home/pi-coding-agent-package-lock.json`) and a fixed `npmDepsHash` keep the
dependency tree reproducible. The bundled CLI lazily resolves a few runtime
packages (quickjs-wasi, photon-node, and others) from its `node_modules`, so
building through `buildNpmPackage` preserves them instead of copying OpenCode's
`fetchurl` zip.

A `pi` launcher (`home/pi-launcher.sh`) execs that pinned store-path bundle
directly under the corrected Node 24 supplied by the locked `nixpkgs-unstable`
input (currently Node 24.20.0). The primary 26.11 input also has a corrected
Node 24; moving Pi to it requires separate worker I/O compatibility checks. The launcher
deliberately has no fallback that searches `PATH` for a floating `pi` install:
the pin is the only source. Home Manager prepends its per-user profile in
session variables and reasserts that ordering in zsh after macOS's `/etc/zshrc`
prepends Homebrew, so after a rebuild new login shells and inherited workers
resolve the launcher even when `/opt/homebrew/bin` comes first in the baseline
PATH.

Verify the pin after a rebuild:

```sh
pi --version   # 1.1.0
```

[Pi Launcher](https://github.com/kunchenguid/homebrew-tap) is also optional and installed from its owner, not declared by this config:

```sh
brew install --cask kunchenguid/tap/pi-launcher
```

Home Manager owns exactly two repository-authored Pi directories: `~/.pi/agent/themes` and `~/.pi/agent/extensions`. It also links `models.json` and `settings.json` as individual files. The local extension directory is for public, repository-authored extensions only - third-party package code never belongs there. Run `/reload` after editing a local extension or other Pi resources. The terminal-title extension shows a spinner while Pi is working, then a completion mark with the session name or current directory. The `rose-pine-moon` theme was authored clean-room from the public [Rosé Pine Moon palette](https://rosepinetheme.com/palette) and Pi's [public theme schema](https://raw.githubusercontent.com/earendil-works/pi/main/packages/coding-agent/src/modes/interactive/theme/theme-schema.json), not from a private or live theme file.

### Pi Calm

`home/.pi/agent/extensions/calm` is a standalone local Pi extension. Home Manager's existing global extensions-directory link makes Pi auto-load it without another declaration. `/calm` toggles a conversation-only presentation mode and is off by default. Its choice is stored locally in `~/.pi/agent/calm` (or the directory selected by `PI_CODING_AGENT_DIR`), not in this repository or Home Manager. Adapted from Firstmate under the bundled MIT license, Calm imports no Firstmate modules and has no Firstmate runtime dependency.

When enabled, Calm hides collapsed thinking and the call/result shells for Pi's seven built-in tools (`read`, `bash`, `edit`, `write`, `grep`, `find`, and `ls`) without leaving blank transcript rows. During an active run it replaces Pi's working row with a two-line animated blue-water, yellow-boat widget. `/calm` restores Pi's stock rendering and preserves the existing Ctrl+O tool-expansion choice.

Calm never changes prompts, tool execution, model context, session data, or ordering. `/share` and `/export` use the complete stock transcript. Generic custom tools, images, and unsupported Pi transcript classes deliberately remain visible because Pi has no safe general-purpose transcript filter. If a future Pi release no longer exports the exact collapsed-thinking rendering seam, Calm logs one diagnostic and leaves only that adapter disabled; all other behavior remains available.

Pi's package system declares three third-party sources in the linked global `settings.json`:

- `npm:pi-web-access@0.14.0` - the exact public npm release for web access.
- `npm:@ryan_nookpi/pi-extension-codex-fast-mode@0.2.6` - the exact public npm release from `ryan_nookpi`.
- `npm:compact-adviser@0.1.12` - the exact public npm release from `kunchenguid` for Pi compaction advice.

The versions are immutable pins, so Pi does not move them during package updates. Deliberate updates require a new source and security audit, followed by an explicit pin change in `home/.pi/agent/settings.json`. On Pi 0.82.0, global settings declarations install missing pinned packages automatically at startup. No one-time install command is required. Pi keeps the downloaded npm package trees in its own unmanaged `~/.pi/agent/npm` runtime directory, outside Home Manager and Git tracking.

All three packages execute with your full user permissions and must be trusted like any other executable code.

Home Manager deliberately does not manage `~/.pi/agent` itself, or Pi authentication, sessions, trust decisions, caches, npm/git package trees, or any other runtime state. The model overrides contain no credentials or endpoint settings, do not choose a default model, and only take effect after you authenticate Pi yourself. This remains an additive post-video layer: it does not install Pi, a launcher, or package source code into this repository.

## OpenCode (Firstmate adapter pin)

OpenCode is installed as a Nix package so a rebuild reproduces the exact
version Firstmate's adapter was verified against. The pin is `1.18.32` and
deliberately stays on the 1.x line: OpenCode 2.0 removed the interactive
`opencode --model` flag the adapter drives, so a 2.x upgrade would silently
break it.

`home.nix` fetches the vendor's official Darwin arm64 release binary for
`v1.18.32` (OpenCode's npm package is a thin installer around the same
self-contained binary) and wraps it with `OPENCODE_DISABLE_AUTOUPDATE=true`.
That gate, together with `autoupdate: false` in the user's own
`~/.config/opencode/opencode.json`, keeps the compatibility pin from moving
on its own. Home Manager only owns the `opencode` package and the shared
`~/.config/opencode/AGENTS.md` symlink; it does not manage `opencode.json`,
so the existing Marginalia MCP server and instructions there are preserved.

After a rebuild, `opencode` is on `PATH` for login shells and the workers they
spawn. Verify the pin and its free model catalog with:

```sh
opencode --version                       # 1.18.32
opencode models | grep -E 'deepseek-v4.1-flash-free|glm-5.3-flash-free'
```

## Notes

The first time you launch `nvim`, it bootstraps [lazy.nvim](https://github.com/folke/lazy.nvim) by cloning plugins from GitHub.
That needs network access once; after that it's offline.
Neovim and WezTerm both use the rose-pine moon theme.
Neovim keeps italics off and uses a transparent background on macOS, Windows, and WSL so it matches the terminal setup.

## License

This repo is licensed under MIT No Attribution.
See `LICENSE`.
