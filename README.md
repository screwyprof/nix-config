# nix-config

Personal Nix configuration for macOS using Nix Flakes, nix-darwin, home-manager, and nix-homebrew.

**Quick Links:**
- [Architecture Documentation](docs/architecture.md) - Technical patterns and system organization
- [Decision Journal](docs/DECISIONS.md) - Chronological record of significant changes

---

## What & Why

**Problem**: Setting up new dev machines is tedious and error-prone. Installing 50+ tools, recreating years of customizations, dealing with version conflicts between projects. Every setup takes 4-8 hours and something is always forgotten.

**Solution**: This nix-config uses Nix flakes to make my entire system reproducible. One command sets up everything exactly how I like it. Projects get isolated environments via `direnv + nix`, so no more "works on my machine" issues.

**Reality Check**: I only set up 2-3 new machines per year, but I switch between projects daily. The real win is seamless project environment switching and fearless experimentation.

## Architecture

See [`docs/architecture.md`](docs/architecture.md) for technical details.

## What's Included

**CLI Tools** (50+):
- Modern replacements: `eza` (ls), `bat` (cat), `fd` (find), `ripgrep` (grep)
- Shell: ZSH with ZIM framework, Powerlevel10k prompt
- Dev tools: Git with delta, fzf everywhere, direnv
- Custom packages: `alias-teacher` (helps learn my own aliases), `mysides` (Finder sidebar management)

**Development Environments**:
- Go/Rust/Claude dev shells via [nix-devx](https://github.com/screwyprof/nix-devx) (`dev <name>` wrapper)
- Project isolation via `direnv + flake.nix` (this is the real magic)
- Pre-commit hooks, formatters, linters

**System Features**:
- TouchID for sudo
- Weekly garbage collection
- Unified theming (Dracula via base24)
- GNU utils prepended to PATH (sanity on macOS)

**Via Homebrew** (nix-homebrew manages these):
- GUI apps: Bitwarden, Firefox, iTerm2, JetBrains Toolbox, etc.
- Mac App Store: Bear, Noir, AdGuard for Safari

## Setup

First-time setup on a fresh Mac. I only do this 2-3 times a year, so it's written down.

### Prerequisites

1. **Xcode Command Line Tools** (for git):
   ```bash
   xcode-select --install
   ```

2. **Rosetta 2** — optional, for x86 apps on Apple Silicon:
   ```bash
   softwareupdate --install-rosetta --agree-to-license
   ```

3. **Nix** package manager:
   ```bash
   sh <(curl -L https://nixos.org/nix/install)
   ```

4. **Clone this repo**:
   ```bash
   git clone https://github.com/screwyprof/nix-config.git ~/nix-config
   cd ~/nix-config
   ```

5. **Grant the terminal App Management** (System Settings → Privacy & Security → App Management; Full Disk Access also covers it) and restart it. Casks that modify app bundles in `/Applications` (Parallels Desktop) need it, and macOS denies it silently, with no prompt, to command-line tools. home-manager needs it too, to update its app copies.

6. **Restore the age key** to `~/.config/sops/age/keys.txt` (mode 600). sops-nix decrypts secrets at login; without the key it fails once and stays failed until re-run:
   ```bash
   launchctl kickstart -k gui/$(id -u)/org.nix-community.home.sops-nix
   ```

### First Build

nix-darwin needs to take over the shell rc files, so move the defaults aside first:

```bash
sudo mv /etc/bashrc /etc/bashrc.before-nix-darwin
sudo mv /etc/zshrc  /etc/zshrc.before-nix-darwin

# Bootstrap nix-darwin with this flake (the host is "macbook"). Not under `sudo`: it asks for your password itself.
nix --extra-experimental-features "nix-command flakes" run nix-darwin -- switch --sudo --flake '.#macbook'
```

Every rebuild after that just uses the alias:

```bash
nix-rebuild-host      # darwin-rebuild switch --sudo --flake '.#macbook'
```

### Post-Install

- **devbox**: its repo is private, so sign in to GitHub, then install it in a new terminal. `devbox-update` updates it from then on:
  ```bash
  gh auth login --git-protocol ssh --skip-ssh-key
  nix profile add --refresh 'git+https://github.com/screwyprof/devbox?ref=main#client'
  ```
- **Projects symlink**: the build creates `~/Projects → ~/Documents/Projects`. It starts working once that folder exists (and iCloud finishes syncing, if you sync Documents).
- **Safari extensions**: enable **Noir** and **AdGuard for Safari** in Safari → Settings → Extensions. The build installs them from the App Store, but macOS requires toggling them on by hand.

## Commands I Actually Use

```bash
# System management
nix-upgrade           # Update all but a new VS Code: try it on the Mac, commit, push, say what is left to do
nix-rebuild-host      # Rebuild macbook
nix-check             # Run flake checks + pre-commit hooks
nix-update            # Update all flake inputs, dev/ too
nix-fmt               # Format Nix files
nix-cleanup           # Garbage collect + optimize
unquarantine <file>   # Let macOS open a download it blocks

# devbox: new version on the Mac, then on the VM. No system rebuild
devbox-update

# Development (via nix-devx)
dev go                # Go dev shell
dev rust              # Rust dev shell
dev claude            # Claude + MCP servers (restricted)

# The nix-devx pinned in flake.lock. Set NIX_DEVX=/path/to/nix-devx for a local clone
# Reality: I just create flake.nix per project
# Just cd into any project with flake.nix and direnv does the rest
```

## devbox surfaces (Linux)

Three homes the Mac config doesn't cover: the devbox **node**, the **cage** I actually work in, and a
**native project's** home. None has a host config here — the node's NixOS config lives in the devbox
repo, and a cage's system closure is built by devbox — so they are standalone `homeConfigurations`.
devbox places them: `devbox vm apply` the node's, `devbox up` a cage's. The commands below are for applying an edit by hand.

Once the node config is active, the first two have a command (from `devbox-host`):

```bash
nix-rebuild-devbox                 # the node's own home            (run from this repo)
nix-rebuild-cage payment           # a cage's /home/dev             (run from this repo)
root                               # on the node: a root shell with my tools
```

A native project runs uncaged as the operator with `$HOME` rewritten to `/work/projects/<name>/home`, so that home
needs its own generation: `.zshenv` and `.config/zsh/*` bake the home path. Its session flake declares that home, with
`lib.nativeProjectHomeConfig`, and `devbox up` places it. The same goes for a cage whose session flake declares a home;
`nix-rebuild-cage` is for one that does not.

One project can differ from the rest. Add a file under `modules/`, for example `modules/users/happygopher/payment.nix`:

```nix
{
  # `devbox-native@payment` for a native project
  flake.modules.homeManager."devbox-cage@payment" = {
    programs.bat.config.theme = "Nord";
  };
}
```

That project gets the usual home plus this module. The themes of bat and delta are defaults, so a plain value replaces
them. So is `MOOR`, but it holds all of moor's options: repeat the ones you keep. Other settings may need `lib.mkForce`.
A cage whose session flake declares a home does not get its module.

The long forms, and what to use the first time:

```bash
# The node's own home (/home/happygopher.guest)
nix build '.#homeConfigurations.devbox-host.activationPackage' && ./result/activate

# A cage's /home/dev — build on the node, activate INSIDE the cage.
# Pass the STORE PATH, not ./result: a cage binds /nix/store but not this repo,
# so a result symlink here is invisible in there.
# A project with a module of its own: '.#homeConfigurations."devbox-cage@<project>".activationPackage'
OUT=$(nix build --no-link --print-out-paths '.#homeConfigurations.devbox-cage.activationPackage')
# Root it on the node: garbage collection runs there, and cannot see the cage's own roots. `cage-home-` moves last,
# because a failed activation leaves the old home in use.
ROOTS=/nix/var/nix/gcroots/devbox
sudo nix-store --realise --add-root "$ROOTS/next-home-<project>" "$OUT" &&
  sudo systemd-run --machine=<project> --uid=dev --pipe --wait --quiet \
    --setenv=PATH=/run/current-system/sw/bin:/run/wrappers/bin "$OUT/activate" &&
  sudo nix-store --realise --add-root "$ROOTS/cage-home-<project>" "$OUT" &&
  sudo rm "$ROOTS/next-home-<project>"
```

**Standalone has no `-b backup` flag.** If activation refuses with "would be clobbered", move the files
aside first — `mv ~/.bashrc ~/.bashrc.pre-hm` — then re-run. Worth reading the list before you do: an
undeclared line in `~/.config/git/ignore` was nearly lost that way (it's declared in `dev-git` now).

**zsh needs the handoff, not a chsh.** Both the node and the cage log you into `bash`, and the cage's
shell is set by devbox's security floor, which deliberately carries no user preferences. So home-manager
supplies `zsh` in the user profile and `programs.bash.initExtra` execs it for interactive shells only —
scripts, `ssh <host> <command>` and devbox's session rail stay on bash.

**Extensions differ by surface, and all come from `nix-devx`'s [vetted
catalog](https://github.com/screwyprof/nix-devx/blob/main/docs/vscode-catalog.md).** The Mac and the node get
their sets from here. A project whose session flake turns `editors.vscode` on gets the theme from here and the rest from
that flake. The Mac's VS Code disables any extension the catalog does not list, in remote windows too,
so add it to the catalog first.

## Honest Trade-offs

**Accepted**:
- 50GB Nix store — Complete reproducibility
- High complexity — But AI makes it manageable now
- macOS plus devbox — Optimized for what I actually use
- Some maintenance time — Worth it for daily productivity
- ~10min rebuilds — Acceptable for full system updates

**Rejected**:
- Cross-platform purity (this is macOS and devbox, nothing else)
- Team-friendly (this is MY config, use at your own risk)
- Minimal/simple (I want all my tools configured perfectly)

## Lessons Learned

1. **Complexity creeps**: Each tool integration led to another
2. **Documentation matters**: Git commits aren't enough context
3. **Perfection trap**: Some things are good enough
4. **AI changes everything**: Nix complexity less scary with Claude — this is THE game changer that makes Nix viable for personal use
5. **YAGNI applies to infra too**: Multi-user, multi-platform support removed when not actually used

## Technical Choices Worth Remembering

- **ZIM over Oh-My-Zsh**: Performance matters when you live in the terminal
- **nix-darwin + home-manager**: System + user separation is worth the complexity
- **direnv**: The magic that makes project switching seamless
- **Weekly GC**: Automated via launchd, keeps store from growing infinitely
- **Flake-parts partitions**: Dev tooling doesn't slow down system evaluation

---

*This README is for future me who's forgotten how everything works. Hi future me! The answers you seek are in the git history, AI assistants, and that `docs/DECISIONS.md` file you hopefully created. Don't overthink it.*
