{
  config,
  inputs,
  ...
}:
{
  # The operator's home on the devbox NODE — the surface devbox does not manage.
  #
  # No containment here (an extension runs as the operator, with node privileges) and no isolation
  # available: the Remote-SSH server is per host+user, so every folder opened on the node shares one
  # extensions dir. Minimise and declare rather than isolate.
  flake.modules.homeManager.devbox-host =
    {
      pkgs,
      lib,
      # Off for a native PROJECT home (`flake.lib.nativeProjectHomeConfig`), which declares its own extensions.
      # A module arg rather than an option so this file needs no `options`/`config` split.
      placeVscodeExtensions,
      ...
    }:
    let
      devx = inputs.nix-devx.lib;
      # The remote server + CLI for every commit pinned in `vscode-remote.nix` (the Mac's client). Placing them is what
      # stops Remote-SSH fetching ~635MB into this home on every fresh connect: both of its install gates
      # are existence checks, and a store symlink satisfies them.
      r = config.flake.lib.vscodeRemote pkgs;
    in
    {
      imports = with config.flake.modules.homeManager; [
        inputs.nix-devx.homeModules.editors-vscode
        happygopher-identity
        dev-direnv
        dev-git
        dev-go-telemetry
        dev-git-https-remotes
        dev-nix
        core-vim
        cli-bat
        cli-eza
        cli-fzf
        cli-jq
        cli-zoxide
        cli-zsh
      ];

      # The DEFAULT lives here rather than as a pattern default: the module system resolves a module
      # argument through `_module.args`, so a `? true` in the formals is not consulted.
      _module.args.placeVscodeExtensions = lib.mkDefault true;

      home = {
        # `happygopher`, not `happygopher.guest` — only the HOME PATH carries lima's suffix, and
        # home-manager validates this against $USER.
        username = "happygopher";
        homeDirectory = "/home/happygopher.guest";
        stateVersion = "24.11";

        # On every home: the server must match the Mac's client, whatever the extensions.
        file = r.serverFiles;
      };

      # No Go: Go work happens in cages, which declare it themselves.
      editors.vscode = lib.mkIf placeVscodeExtensions {
        enable = true;
        extensions = with devx.vscodeExtensionsFor pkgs; direnv ++ errorlens ++ claude ++ nix ++ rust;
        settings = with devx.vscodeSettings; direnv // nix // rust;
      };

      # The rebuild commands, kept out of the general `dev-nix` the Mac also imports. Both are NODE commands, run from
      # inside this repo: a cage has no machinectl to activate itself. A project's own home needs neither, `devbox up`
      # places it.
      programs = {
        zsh.initContent = lib.mkAfter ''
          function nix-rebuild-devbox() {
            local out
            out=$(nix build --no-link --print-out-paths ".#homeConfigurations.devbox-host.activationPackage") || return
            # `env -i`, an ALLOWLIST rather than a list of variables to drop:
            # this runs in the operator's interactive shell, which inside a devbox NATIVE session has
            # sourced that project's `<slug>.env` — `nix print-dev-env` output ending in
            # `eval "$shellHook"`. So a project exports a variable and the operator's next rebuild of
            # their OWN LOGIN HOME carries it into activation. `activate` invokes nix clients ~20 times
            # and honours `NIX_STATE_DIR` at its line 53; `NIX_CONFIG` sets `plugin-files`, which those
            # clients `dlopen` before daemon trust negotiation. Same uid, same vector, bigger target.
            #
            # `USER` is part of the allowlist rather than merely passed through: it is unset in a
            # NON-INTERACTIVE shell and `activate` dies `USER: unbound variable` at its line 54, which is
            # exactly where an operator types this — a VS Code terminal on the node inherits sshd's
            # environment, not a login shell's.
            #
            # `nix-rebuild-cage` needs NEITHER guard, and not because its target is the cage's home —
            # because the environment does not cross at all. Measured: `sudo` resets it and
            # `machinectl shell` opens a fresh logind session, so a poisoned `NIX_CONFIG` arrives unset,
            # with `USER=dev` and `HOME=/home/dev` from passwd.
            env -i \
              HOME="$HOME" \
              USER="$(id -un)" \
              TERM="''${TERM:-dumb}" \
              PATH=/run/wrappers/bin:/run/current-system/sw/bin \
              NIX_USER_CONF_FILES= \
              "$out/activate"
          }

          # STORE PATH, never ./result: a cage binds /nix/store but not this repo.
          function nix-rebuild-cage() {
            local project="$1"
            if [[ -z "$project" ]]; then
              echo "usage: nix-rebuild-cage <project>" >&2
              return 2
            fi
            local out
            out=$(nix build --no-link --print-out-paths ".#homeConfigurations.devbox-cage.activationPackage") || return

            # ROOT IT FROM THE NODE, before activating. home-manager roots its own generation at
            # `$HOME/.local/state/nix/...` — but a cage's `$HOME` is `/home/dev`, which does NOT exist on the
            # node, so nix drops those roots as stale links and the generation is unrooted from the only
            # place GC actually runs. Everything the cage home points at (the placed VS Code server and CLI
            # live *inside* the generation's `home-manager-files`) would then be collected by the next
            # `nix-collect-garbage`, leaving dangling symlinks and a ~635MB re-download per cage. Observed:
            # an activation package built minutes earlier was collected mid-session.
            #
            # NAME CONTRACT — `cage-home-<slug>` is agreed with devbox and must not be renamed on one side
            # alone. It deliberately avoids `-vscode-server-`, the infix devbox's gcroot reaper matches on
            # (`prune.rs` `gather_vscode_roots`), so this root is invisible to that sweep — which is also why
            # nothing reaps it today. devbox screwyprof/devbox#355 adds `cage-home-` to the same reaper that
            # already handles `extensions-<slug>`, so a `devbox rm` stops leaving the generation pinned.
            # Renaming this prefix here silently orphans that reaper; renaming it there silently leaks.
            sudo nix-store --realise --add-root "/nix/var/nix/gcroots/devbox/cage-home-$project" "$out" > /dev/null || return

            sudo machinectl shell "dev@$project" /run/current-system/sw/bin/bash -lc "$out/activate"
          }
        '';

        # Login shell is bash here and in cages; home-manager supplies zsh in the user profile and
        # bash execs it for INTERACTIVE shells only, so scripts and `ssh <host> <cmd>` are unaffected.
        bash = {
          enable = true;
          # bash only springboards to zsh (initExtra below), so completion is never used — and the
          # default sources it unguarded, which errors on nixpkgs' minimal bash.
          enableCompletion = false;
          initExtra = ''
            # Not for `bash -ic <command>`, and not for a bash opened from zsh. SHLVL is 1 in a fresh
            # session, whose parent can also be zsh (`devbox ssh` run from one).
            if [[ $- == *i* && -z ''${BASH_EXECUTION_STRING-} ]] && command -v zsh > /dev/null &&
              [[ $SHLVL == 1 || $(command cat "/proc/$PPID/comm" 2> /dev/null) != zsh ]]; then
              exec zsh -l
            fi
          '';
        };

        home-manager.enable = true;
      };
    };
}
