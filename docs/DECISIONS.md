# Decision Journal

A chronological record of decisions made in `nix-config`, capturing what sparked each change, the journey to solution, and lessons learned.

---

## 001: BMad Integration

**What sparked this:** Needed a structured approach to AI-assisted development but kept getting lost in complex work without clear workflow.

**The journey:** Started exploring various AI agent frameworks. Found [BMad-Method](https://github.com/bmadcode/BMAD-METHOD) which provides clear agent roles (Analyst, PM, Architect, Dev, etc..) and workflows for both new projects and existing codebases.

**What we tried:**

1. Ad-hoc AI assistance → Too unstructured, kept losing context
2. Custom agent definitions → Too much work to maintain
3. `BMad-Method` → Perfect balance of structure and flexibility

**Outcome:** Packaged `BMad` as nix derivation for `v4.34.0`, integrated into development flow in this project. Now have systematic approach to complex work.

**Future Me Notes:** When tackling complex tasks, start with BMad agents for structured brainstorming. Don't use all agents for simple tasks - that's overkill.

---

## 002: Update BMad to v4.35.3

**Context:** Wanted to update BMad to latest version (`v4.35.3`). Changed the version field but kept old hashes. Rebuild succeeded but was still running old version! This revealed a confusing `buildNpmPackage` behavior where updating version without hashes silently serves cached content.

**The Plot Twist:** Changed version to `v4.35.3` but rebuild gave old version! In `buildNpmPackage`, the hash determines what gets fetched - version is just metadata.

**What we learned:**

- `buildNpmPackage` has TWO hashes: source hash and `npmDepsHash`
- Both must be updated when version changes
- Old hash = old content, regardless of version string  
- No warnings when version/hash mismatch - just wrong version
- Nix store caching made it seem like build "worked"

**Outcome:** Fixed BMad hashes to properly update from `v4.34.0` to `v4.35.3`. Used `nix-prefetch-github` for source hash and `lib.fakeHash` technique for `npmDepsHash`. Created our first idea document at `docs/ideas/nix-package-version-hash-mismatch.md` to explore ways to prevent this confusing behavior in the future.

**Future Me Notes:** For NPM packages: Always use `lib.fakeHash` for BOTH hashes when updating versions! The silent failure is the worst part - you think you updated but didn't. We should think about improving this process.

---

## 003: Package markdown-tree-parser for BMad sharding

**Context:** While investigating `BMad`'s document sharding feature (`*shard-doc`), discovered it expects `md-tree` command to be available but doesn't provide it. BMad assumes users will install `@kayvan/markdown-tree-parser` globally via npm.

**The Discovery:** Found in `.bmad-core/tasks/shard-doc.md` that BMad checks for `markdownExploder: true` in config, then tries to run `md-tree explode` command. Without this tool, BMad falls back to manual sharding.

**What we tried:**

1. Check if `BMad` bundles the tool → No, it expects global install
2. Look for alternative → None, BMad specifically needs `md-tree`
3. Package it in Nix → Success! Provides exact command BMad expects

**Outcome:** Created Nix package for markdown-tree-parser `v1.6.0`, added to flake overlays, included in `ai-tools.nix`. Now BMad's sharding works seamlessly without manual npm installs.

**Future Me Notes:** This makes `BMad` more self-contained in our Nix environment. The `md-tree` command is now available system-wide.

---

## 004: Remove BMad Integration

**Context:** After integrating BMad as a Nix package and using it for several months, realized it was overkill for personal workflow. The structured agent approach (Analyst, PM, Architect, Dev, etc.) and extensive workflows were designed for team environments, not solo development.

**The journey:** Initially adopted BMad to bring structure to complex development tasks. Created Nix packages for both BMad (v4.34.0, updated to v4.35.3) and its dependency markdown-tree-parser. However, in practice:

1. **Too much overhead** - Simple tasks didn't need full agent orchestration
2. **Solo workflow mismatch** - Roles like PM, QA, SM designed for teams
3. **Complexity vs benefit** - Setup and maintenance outweighed advantages
4. **Better alternatives** - Direct Claude Code interaction more efficient for solo work

**What we tried:**
1. Full BMad integration with all agents → Too heavyweight for this project
2. Selective agent usage → Still required maintaining entire framework
3. Direct Claude Code usage → Simpler, more effective

**What got removed:**
- `.bmad-core/` directory (96 files): agents, workflows, checklists, templates
- `.claude/commands/BMad/`: BMad slash commands
- BMad-related documentation: `docs/bmad-method.md`

**Outcome:** Streamlined configuration by removing BMad framework entirely.

**Lessons learned:**
- Team-oriented frameworks don't always translate well to solo workflows
- More structure ≠ more productivity for individual developers
- YAGNI principle applies to development tools too
- Better to start simple and add complexity when actually needed

**Future Me Notes:** Don't reinstitute heavy frameworks unless there's a clear, demonstrated need. For personal projects, direct AI interaction with proper planning (when needed) works better than rigid agent systems. If document sharding becomes important, markdown-tree-parser is still available.

---

## 005: From monolithic flake to dendritic flake-parts + import-tree

**What sparked this:** The monolithic `flake.nix` had grown to ~300 lines with hand-rolled `forAllSystems`/`genAttrs`, `nixpkgsFor`, `mkDarwinSystem`, `mkHomeManagerConfig`, overlays, and perSystem assembly all in one file. Adding anything meant scrolling through unrelated code. Wanted a modular structure where each concern lives in its own file.

**The journey:** This was a multi-step evolution, not a single refactor. Each step revealed problems with the previous approach.

**Step 1 — Adopt flake-parts:** Replaced the manual `forAllSystems` boilerplate with `flake-parts.lib.mkFlake` and `perSystem`. This alone eliminated ~50 lines of plumbing. The `treefmt-nix` and `git-hooks.nix` flakeModules auto-wire `formatter` and `checks` — things we were doing by hand.

**Step 2 — Add import-tree (dendritic pattern):** Studied three reference implementations (Doc-Steve, drupol, GaetanLepage). Split the monolith into ~8 files under `modules/`. Added `import-tree` so every `.nix` file is auto-discovered. `flake.nix` became one line: `inputs.import-tree ./modules`.

Initially cargo-culted the Gaetan-style "wrapper pattern" — standard NixOS/HM modules in `_`-prefixed directories (hidden from import-tree), with thin flake-parts wrappers exposing them as `flake.modules.*`. This meant every module was two files: a wrapper and the real implementation.

**Step 3 — Realize wrappers were wrong:** Every edit required touching two files. Questioned: do we need the `_`-prefix convention at all? Turns out `flake.modules.homeManager.foo = { ... }` works inline in a flake-parts module — no need for a separate "standard" module. The whole two-layer pattern was cargo-culted from reference repos that had NixOS configs with different constraints.

**The hard parts:**

1. **specialArgs rabbit hole** — The builder passed `inputs`, `self`, `hostname` via `specialArgs` and `extraSpecialArgs` so darwin/HM modules could access them. Traced every usage and discovered they were ALL already available through flake-parts closures. The darwin module file captures `inputs` in its outer scope (the flake-parts module args), so the inner darwin module never needed specialArgs. Removing this was the biggest "aha" — zero specialArgs remain.

2. **Where do overlays belong?** — Had overlays in a custom `_module.args.nixpkgsOverlays` passed through the builder. Realized `flake.overlays.default` is a standard flake output consumed by `nixpkgs.overlays` in the darwin system config AND `perSystem`. No custom plumbing needed.

3. **User module confusion** — Had three separate options: `users` (list of usernames), `homeManagerModules` (shared HM modules), `userHomeManagerModules` (per-user HM modules). Nobody could tell them apart. Collapsed into one: `users = attrsOf (listOf deferredModule)` where keys are usernames and values are per-user modules. Default modules baked into the builder.

4. **Tried to co-locate users with hosts** — Wanted user config files inside host directories. Hit import-tree constraint: it discovers ALL `.nix` files recursively. Tried `_` prefix (hidden but ugly), tried data-only folders (import-tree ignores non-`.nix` files, but then config must be inline). Accepted that `modules/users/` as a separate directory is the right trade-off.

5. **Dev tooling partition** — Cloned the flake-parts repo itself to study how they isolate dev dependencies. Their `dev/` has its own `flake.nix` + `flake.lock`, and `partitions.nix` routes `devShells`/`checks`/`formatter` to that scope. Copied the pattern directly. System evaluation (`darwinConfigurations`) no longer fetches pre-commit-hooks, treefmt-nix, or nix-filter. One gotcha: statix complained about repeated attribute keys — `partitionedAttrs` needed to be a single attrset, not separate assignments.

6. **`mkPkgs` and meta indirection** — Had a `mkPkgs` helper function and `meta.nix` with a loose `attrsOf unspecified` type just for `systemAdmin.username`. Replaced `mkPkgs` with native `nixpkgs.overlays` + `nixpkgs.config.allowUnfree` in the darwin system config. Inlined `systemAdmin` as a let binding. Deleted both files.

7. **spotlight coupling** — `spotlight.nix` reached into `config.home-manager.users` to discover usernames. Decoupled it by adding an explicit `spotlight.users` option set by the builder.

**What we learned:**

- **specialArgs is a code smell in flake-parts.** If you're passing inputs/self via specialArgs, you probably already have them in the module closure. Check before adding plumbing.
- **Question every indirection.** `mkPkgs` helper, `meta.nix` module, `_module.args.nixpkgsOverlays` — all replaced by standard Nix patterns (`nixpkgs.overlays`, `flake.overlays.default`, let bindings). If a helper only exists to pass data between two places, there's probably a direct way.
- **YAGNI for infra too.** Removed parallels host/user, Linux modules. The config pretended to support multi-user/multi-platform when it didn't. Kept `aarch64-linux` in systems for the devbox node and cage homes.
- **Evolve incrementally, don't design upfront.** Each step (flake-parts → import-tree → flatten) was informed by pain from the previous step. If we'd tried to design the final structure upfront, we'd have gotten it wrong.

**Future Me Notes:** Every `.nix` file in `modules/` is auto-discovered. Non-`.nix` files (configs, plists, yaml) are ignored by import-tree. Adding a module = create one file. If you need multi-user back, it's ~20 minutes of work on the builder. Don't pre-build infrastructure for hypotheticals.

---

## 006: Zimfw cleanup and structured zmodules with cached init

**What sparked this:** `zoxide init zsh` and `fzf --zsh` both generate shell init dynamically and benefit from caching. The zoxide caching was hand-written in `zim-plugins/plugins/zoxide.zsh`; adding fzf would mean duplicating the same store-path sidecar pattern. Also noticed accumulated cruft in the zsh config.

**What changed:**

1. **Completions refactored** — Replaced `zimfw/completion` (built-in zim module) with custom `zim-plugins/completion.zsh` that consolidates all completion zstyles in one place. Removed scattered completion zstyles from `fzf.nix` (`initAfterZim` block with `zstyle -d` fixups) and `zimfw.nix` (`rehash true`, `accept-exact`). Removed SSH host completion zstyles from `fzf.nix` (redundant with fzf-tab preview which already queries the same sources).

2. **Removed duplicated keybindings** — `historySearch` config and `initAfterZim` keybindings (`^A`, `^E`, `^[f`, `^[b`) were all already provided by `zimfw/input` + emacs keymap (`bindkey -e`).

3. **Removed `enhanced-paste.zsh`** — Was a custom zim plugin for bracketed paste handling, but `zle_highlight+=(paste:none)` in `initContent` handles the paste highlight issue directly.

4. **`zmodules` type extended** — From `types.listOf types.str` to `types.listOf (types.either types.str zmoduleType)`. Strings still work. Structured attrsets support `path`/`source`/`fpath` and a `cachedInit` field that auto-generates a caching wrapper script via `pkgs.writeTextDir`. The wrapper caches command output in `$ZIM_HOME/modules/<name>/cached.zsh` and invalidates when the binary's store path changes.

5. **Shell config cleanup** — Removed redundant GNU utils aliases (`grep`, `sed`, `awk`, `tar`, `make`) since PATH already prepends GNU bin dirs. Unified the package list and PATH into a single `gnuUtils` variable in `gnu-utils.nix` (was duplicated across two files). Removed `gnutls` (C library, not a CLI tool). Extracted eza config from `zsh.nix` into `eza.nix`. Removed hardcoded `TERM=xterm-256color` and redundant `K9S_EDITOR`.

**Key files:**
- `pkgs/zimfw-nix/modules/zimfw.nix` — `zmoduleType`, `renderZmodule`, `cachedInitScript`
- `pkgs/zim-plugins/plugins/completion.zsh` — consolidated completion zstyles
- `modules/home/cli/eza.nix` — new, extracted from `zsh.nix`
- `modules/home/core/gnu-utils.nix` — packages + PATH in one place

**Gotcha:** zsh's `commands` hash maps bare names (`fzf`) not full paths (`/nix/store/.../bin/fzf`). The `cachedInitScript` uses `builtins.baseNameOf` for the lookup but full Nix store paths for execution.

**Usage:** `{ cachedInit = ["${pkgs.fzf}/bin/fzf" "--zsh"]; }` as a zmodule entry. The wrapper, caching, invalidation, and zmodule wiring are all automatic.

---

## 007: Move bmad-method (and markdown-tree-parser) to nix-devx

**What sparked this:** A nixpkgs update marked `nodejs-20.20.2` as insecure (Node 20 reached EOL April 2026), and `nix flake check` started refusing to evaluate. The only consumers of Node 20 were `pkgs/bmad-method` and `pkgs/markdown-tree-parser`.

**The journey:** First bumped both packages to `nodejs_22` to fix the eval error. Then asked the better question: who actually uses these? Grep showed both were orphans — exposed via the overlay and the flake `packages` output, but never installed in any system or home profile. They only existed for ad-hoc `nix run`. The decision journal already documented (entry 004) that the BMad framework integration was removed from this repo; the Nix packages were leftovers.

**Outcome:** Deleted `pkgs/bmad-method/` and `pkgs/markdown-tree-parser/` and their overlay/packages entries in `modules/flake/nixpkgs.nix`. Dev tooling like this is now managed per-project: `bmad-method` is packaged in the `nix-devx` project (dev shells and dev tools), not in the system flake.

**Future Me Notes:** The system flake is for system configuration; project/dev tools belong in `nix-devx`. If a package in this repo isn't referenced by any system or home profile, it probably shouldn't be here — orphaned flake `packages` outputs still cost maintenance (version bumps, EOL runtimes, eval failures in `nix flake check`).

---

## 008: Remote VS Code extensions become an immutable store dir

**What sparked this:** devbox is getting out of the editor business (screwyprof/devbox#460), so the
`.vscode-server/extensions` directory it materialises for every project has to move here. The obvious port
was the shape devbox uses — per-entry symlinks into a writable dir — but the mutable/immutable question had
never actually been decided for the SERVER side, only for the client.

**The journey:** devbox's own decision record kept mutable on three legs, and all three failed on
inspection. (1) "home-manager cannot place a server extensions dir" — it already does, on the login home,
via this repo. (2) "mutable fails soft on a reflex `code --install-extension`" — it does not fail, it
SUCCEEDS and gets reverted later; and under per-entry `home.file` it is worse still, because home-manager
prunes only what it managed, so an ad-hoc install survives every rebuild as undeclared drift. (3) "do not
replace working code" — the working code is devbox's, and it is being deleted.

Mutable also needs machinery immutable does not: the server writes `extensions.json` itself and does NOT
reconcile it, so removing an extension leaves the entry listed as `isValid: false`, warning on every
connect. Fixing that needs a sentinel file plus `home.file`'s `onChange`.

**What we tried:**

1. Per-entry links, delete `extensions.json` on every activation → blind invalidation, no change detection
2. Per-entry links + a store-path-keyed sentinel with `onChange` → works, but is machinery in service of a
   shape we did not want; this is what home-manager itself does for `mutableExtensionsDir = true`
3. One symlink to a `buildEnv` carrying a nix-generated manifest (`vscode-utils.toExtensionJson`) →
   adopted; staleness becomes impossible because the manifest is replaced with the directory

**Moved:** `mkServerExtensions` is gone since 013; `nix-devx` packages the directory, immutable only.

**Outcome:** `flake.lib.vscode.mkServerExtensions { pkgs, exts, mutable ? false }`, defaulting to
immutable and matching `vscode.nix`'s `mutableExtensionsDir = false` on the client. Both branches return
`home.file` entries, so switching is one argument, not a rewrite. Measured against the real server
(v1.129.1): the generated manifest is accepted (`--list-extensions --show-versions`, exit 0, all 7 with
versions); listing from a `0555` dir is exit 0; and a rebuilt env of 7 → 4 lists exactly 4 with no stale
entries — removal works by construction. The cost is that `--install-extension` dies with `EACCES` and an
unhandled `name: 'Extract'` exception, which is the same cost the client already pays.

**Why this is a feature, not a cost:** you cannot install an extension without declaring it, which forces
reviewing and pinning it before it ever runs. The reflex `--install-extension` becoming an error is the
mechanism that enforces that, not a wart to be softened.

**The security claim, bounded honestly:** an immutable install dir is NOT containment and must never be
sold as one. **The extension host runs as the user**, so an extension writes anywhere that user can —
`data/User/globalStorage`, `workspaceStorage`, `Machine`, `logs`, the workspace, the rest of `$HOME`, and
on the login home that means node privileges. `devbox-host.nix` already states the position: "No
containment here ... Minimise and declare rather than isolate."

What immutability actually buys is INTEGRITY, not confinement: an extension cannot mutate its own
installed bytes, so the store hash stays the truth about what runs and a self-updating or self-patching
extension cannot silently diverge from what nix declares. Combined with declare-before-install, that means
the set is reviewable and the bytes are pinned — which is the whole of the guarantee. Confinement, where
it exists at all, comes from the cage, not from a directory mode.

**The recorded revisit trigger did NOT fire, and this is not it firing.** devbox's `decisions.md`
(#374/#375) says to revisit only "if an ad-hoc install into a read-only extensions dir ever returns a
graceful 'this is managed' refusal instead of an unhandled exception". It still crashes — measured here:
`EACCES` then `name: 'Extract'`, exit 1. What changed is the surrounding facts, not VS Code's behaviour:
legs 1-3 above fell, so the trigger stopped being the right test rather than being met. Recorded
explicitly because the next reader will find that trigger and assume it was satisfied.

**MIGRATION — the one irreversible step in this change.** Before the first activation, each home needs
`rm -rf ~/.vscode-server/extensions`. That directory holds files home-manager never managed — the server's
`extensions.json` AND anything installed by hand — and home-manager refuses to clobber them. Nothing else
here loses data; this does, for whatever a user installed ad hoc. Do it deliberately, per home.

**Future Me Notes:** The manifest is not optional garnish — an immutable dir without `extensions.json` is
broken outright ("Unable to read file ... extensions.json"), not merely install-hostile. Switching back to
mutable needs nothing. Revisit if VS Code ever starts refusing an ad-hoc install gracefully instead of
crashing — then mutable's one remaining argument disappears too.

---

## 009: WITHDRAWN — `projectExtensionsDir` on the project bases (superseded by 011)

Entries 009 and 010 described a `projectExtensionsDir` store-path argument on `devbox-cage` and
`nativeProjectHome`, so that devbox could hand each home the project's realised extensions directory.
**That code is deleted and the design is abandoned.** It never had a caller: nothing ever set the
argument, and the devbox side it existed for (screwyprof/devbox#487) could not be written, because an
arbitrary store path cannot enter a pure evaluation — a plain string and `builtins.storePath` are both
refused, so it would have forced `--impure` onto a root-run build that is pure today.

The measurements from those entries that still hold are folded into 011. Kept here rather than deleted
outright because two PRs (#10, #11) shipped it and someone will otherwise wonder where it went.

---

## 011: A project's flake declares its HOME; the operator's taste and the project's toolchain MERGE

**One option pair, defined here, written by both sides, rendered once:**

    editors.vscode.extensions : listOf package     # lists merge
    editors.vscode.settings   : attrsOf anything   # merges per key

A home has ONE `.vscode-server/extensions` and ONE `data/Machine/settings.json`, so two renderers cannot
coexist — the second would replace the first and you would have to choose taste or toolchain. Merging is
therefore forced, not preferred, and it is ordinary module merging: the operator's taste
(`happygopher-vscode-taste`, all `mkDefault`) and the project's declaration land in the same evaluation.

**Who writes what.** This repo: theme, font, keybindings, the server/CLI pin — things that follow the
PERSON. The project's own flake: language extensions and the settings that drive them — things that
follow the CODE, the devshell analogue (devbox #340 §7.0). A project must not set taste; this repo must
not put language extensions in a project base, which is exactly the bug `placeVscodeExtensions` guards
(`devbox-host` picks `base ++ rust` for the OPERATOR's login home — right for a Rust repo, wrong for a Go
one, and never right for a project).

**`nativeProjectHomeConfig`** exposes the config rather than the activationPackage so a project can extend
it, with `placeVscodeExtensions = false` kept inside. `nativeProjectHome` derives from it, so they cannot
drift.

**PROVEN END TO END, 2026-08-08, with no devbox involved beyond the initial bootstrap.** Two projects,
`spike-cage` and `spike-native`, each declaring its own devShell and editor set, built PURE and activated
by hand — the cage via `systemd-run --machine --uid=1000`, native via `HOME=… activate`. Verified through
a real Remote-SSH connect, not `--list-extensions`:

| | result |
|---|---|
| extensions | all present and valid, both tiers |
| settings | theme, font size and `rust-analyzer.check.command` all applied |
| merge | operator theme + project language set in one directory |
| contested key | project's `Solarized Light` beat the operator's `mkDefault "Dracula"` |
| server download | none — every home symlinks ONE shared 560 MB store copy |

**PRECONDITION — the render is OFF by default (`editors.vscode.enable`), and that is a safety gate.**
Every project home that has ever been opened holds a REAL DIRECTORY at `.vscode-server/extensions`;
`checkLinkTargets` refuses to clobber it and aborts the WHOLE activation, which devbox records as a
warning, so the home stalls on its last generation. `mkServerExtensions`' own docstring and 008 both say
switching to immutable needs a one-time `rm -rf` per home. **A home opts in only once that directory is
gone** (screwyprof/devbox#481 reaps them). The first cut of this entry had no gate and its evidence was
two FRESH spikes — structurally the same blind spot as the two withdrawn PRs, on the same row, for the
third time.

**Three things only the real connect caught.** `mkhl.direnv` is REQUIRED and is not in the language
catalog — without it the devShell never reaches the extension host and rust-analyzer activates then dies
`Failed to spawn "rustfmt"`; declaring extensions is not declaring a toolchain. Operator taste must live
in a module BOTH bases import, not in the cage base. And a session directory must be a PLAIN directory —
`git init` there makes a root-owned repo that libgit2 refuses to the operator.

---

## 012: The VS Code server is the operator's, pinned to the Mac's client (the pins moved in 015)

**What sparked this:** Cages kept downloading a ~1.3 GB server with their home "applied". The server commit was
`pkgs.vscode.rev`, and a cage home is evaluated with its SESSION's nixpkgs (`operator.inputs.nixpkgs.follows`), so
each project's lock picked it — testy placed nothing (1.137.0, no pins), archon placed 1.133.0 for a 1.139.1 client.

**Outcome:** The server must match the CLIENT, which only the operator knows, so it belongs to the host configs
(`devbox-host`, `devbox-cage`), never to a project; projects own extensions (nix-devx).
`modules/home/dev/_vscode-pins.nix` declares the commits, maintained by `vscode-pin` in the dev shell (it never
commits — it shows the diff); an assertion on the Mac's `dev-vscode` keeps its client among them, surfaced by
`checks.macbook-evaluates`.
Sessions keep their own nixpkgs. Upgrades go servers first — add the new commit, apply, let cages `up`, then move the
Mac, then drop the old commit; the Mac's `code` wrapper warns when a step is skipped.

---

## 013: VS Code extensions come only from the nix-devx catalog

**What sparked this:** An extension runs with my permissions, and a hijacked publisher account reaches everyone at the
next update. This repo and `nix-devx` each kept their own extension lists, neither of them vetted.

**Outcome:** `nix-devx` holds the catalog: fixed versions, each one reviewed. This repo takes its extensions from it and
keeps none of its own, so `flake.lib.vscode` (the bundles, and `mkServerExtensions` from 008) is gone. Its mutable
branch had no caller. The Mac's `extensions.allowed` is generated from the catalog, so VS Code disables any
other id, built-in extensions aside.

- Dropped, not in the catalog: Dependi, Go Test Explorer and Auto Close Tag. VS Code closes HTML tags by itself.
- Dropped from the Mac only: Even Better TOML, so a local TOML file may open as plain text. Rust work happens on the
  node and in cages, which still have it.
- The allowlist names ids, not versions. With versions, moving the Mac first would disable the extensions of every
  remote home still on the previous catalog. The other way round does not work: an id new to the catalog stays disabled
  until the Mac is rebuilt with it, so for a new extension the Mac goes first.
- What the allowlist does not stop: it compares the id an extension claims. Where Nix places the extensions, Nix fixes
  their content. Elsewhere a newer or fake version of a listed id still runs: a home that
  does not turn `editors.vscode` on, or an extension shipped inside a trusted project once you click Install.
- Go's telemetry is off on the Mac, the node and in project homes.

**Future Me Notes:** `nix flake update nix-devx` brings new extension versions, already reviewed there. Never make its
`nixpkgs-vscode` input follow ours: that input is what was reviewed.

---

## 014: What another project could use lives in nix-devx

**What sparked this:** This repo still carried its own copies of things `nix-devx` has: git hooks, Nix linters for every
shell, editor settings. One gap came from the split itself: the node's login home had the Nix and Rust extensions, but
not the settings that point them at a project's tools.

**Outcome:**

- The `editors.vscode` home options from 011 moved to `nix-devx` as `homeModules.editors-vscode`. This repo sets them.
- Git hooks and the dev shell's Nix tools come from `languages-nix`. The linters left the machine-wide packages: a
  project's shell brings them. nixd and nixfmt are there for a Nix file opened outside a project.
- `dev` opens shells from the `nix-devx` locked here, not from whatever its `main` holds.
- `nix-rebuild-native` is gone. Both devbox commands it called were renamed (`sandbox status` is `status`,
  `vm home-flake` is `vm operator-flake`), and `devbox up` places a declared home. `nativeProjectHome`, its only helper,
  went with it; `nativeProjectHomeConfig` stays, session flakes use it.
- Also gone, unused: the dev container, the Dev Containers extension, pnpm's paths, `rust-overlay`, the devenv cache and
  the z.ai key.

**Stays here:** taste, identity, secrets, and the VS Code server pins from 012, which must match the Mac's client. (015
moved the pins too.)

---

## 015: VS Code itself comes from nix-devx, app and server together

**What sparked this:** The extensions and claude were vetted in `nix-devx`, but VS Code, which runs with the same
permissions, was not vetted anywhere: any `nix flake update` here moved it, and `vscode-pin` only copied the matching
server's hashes. 012 kept the pins here because the server must match the Mac's client, and only this repo knew which
client that is. But this repo can take the client from `nix-devx` as well.

**Outcome:** The Mac's app is `nix-devx`'s `lib.vscode`, and every remote home places `lib.vscodeServerFiles`. Both come
from the same locked `nix-devx`, so they match without a check. `vscode-pin`, the pins and the server module are gone.

- 012 still holds for whose server it is: the host configs place it, never a project. A session flake's own `nix-devx`
  does not decide it.
- `nix-devx` pins two releases, the newest and the one before. That is what makes the upgrade order work: apply on the
  node, let the cages `up`, rebuild the Mac last. The `code` wrapper still warns about a home that was skipped.

**Future Me Notes:** `nix flake update nix-devx` is now what upgrades VS Code. If it is more than one
VS Code release ahead, homes no longer get the server for the Mac's current one. Go through the commits in between, each
with the full upgrade order: `nix flake lock --override-input nix-devx github:screwyprof/nix-devx/<commit>`.
`nix-upgrade` installs on the Mac first, so it leaves `nix-devx` alone when that has a new VS Code, and prints this order.

---

## 016: No container engine on the Mac

**What sparked this:** Containers run inside devbox now. Colima no longer started by itself, but its wrapper script, two
long configs and aliases were still here.

**Outcome:** Colima, the docker client and the docker aliases are gone from the Mac. `lima` stays, because it runs the
devbox VM. Cages keep the docker aliases; their `docker` comes from devbox.

**Future Me Notes:** Removing the config does not remove Colima's virtual machines. `colima delete --data -p <name>`
does, with the images and volumes in them (without `--data` those can stay on disk). It needs the `colima` command: run it
before the rebuild, or later through `nix run nixpkgs#colima`.

---

## 017: What a full review of this repo changed

**What sparked this:** A review of every file, not of a change.

**Outcome:** Things that looked configured but were not:

- The Homebrew taps were not pinned. Without `homebrew-` in the name, brew ignored them and used its online API.
- zstyles in `.zimrc` applied in the first shell only. They are in `.zshrc` now.
- `alias-teacher` refused commands that no alias equals, such as `docker system prune` for an alias that also deletes
  volumes. Hardcore mode now blocks only what an alias does exactly.
- The theme switcher had one theme. It is gone, with gruvbox and `nix-colors`.

**Future Me Notes:** brew now installs what `flake.lock` has, and `nix-upgrade` updates that with the rest. Apps that update
themselves are never moved back to the locked version. Only AnyDesk cannot do that, so it waits for `brew upgrade`.

---

## 018: One project's home can differ from the rest

**What sparked this:** Session flakes are going to stop extending a home from this repo, so that they need not know it.
Until now that was the only way to change something for one project.

**Outcome:** This repo manages homes, so the exceptions live here too. A home-manager module named
`devbox-cage@<project>` or `devbox-native@<project>` is added to that project's home only. It also creates
`homeConfigurations."<that name>"`: `devbox up` already looks for a cage's first, and `nix-upgrade` checks every one of
them, since a cage's own home that fails to build is skipped without a word. A native home has its path built in, so
there is no general one to fall back to: `lib.nativeProjectHomeConfig` stays a function and adds the module itself.

**Future Me Notes:** A session flake that still declares a cage's home extends `devbox-cage`, so it misses the module.
What the project itself needs, such as extensions and editor settings, belongs in its session flake, not here.
