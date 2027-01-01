{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.programs.zsh.zimfw;
  completionsCacheDir = "${config.xdg.cacheHome}/zsh";
  completionDumpFile = "${completionsCacheDir}/zcompdump";

  zimrc = concatStringsSep "\n" (
    [ "zstyle ':zim' disable-version-check yes" ]
    ++ map (mod: "zmodule ${renderZmodule mod}") cfg.zmodules
  );

  # init.zsh is rebuilt when the module list changes.
  initStamp = builtins.hashString "sha256" zimrc;

  cachedInitScript =
    name: command:
    let
      bin = builtins.baseNameOf (builtins.head command);
    in
    pkgs.writeTextDir "share/zsh/cached-init/${name}/init.zsh" ''
      () {
        (( ''${+commands[${bin}]} )) || return 1
        local -r target=''${ZIM_HOME}/modules/${name}/cached.zsh
        local -r bin_path=''${commands[${bin}]:A}
        local -r key="''${bin_path} "${lib.escapeShellArg (lib.escapeShellArgs (builtins.tail command))}
        local -r key_file=''${target}.key
        if [[ ! -s ''${target} || ! -f ''${key_file} || "$(< ''${key_file})" != "''${key}" ]]; then
          mkdir -p ''${target:h}
          ${lib.escapeShellArgs command} >! ''${target} || return 1
          print -r -- "''${key}" >! ''${key_file}
          zcompile -UR ''${target}
        fi
        source ''${target}
      }
    '';

  zmoduleType = types.submodule {
    options = {
      path = mkOption {
        type = types.str;
        default = "";
        description = "Module path (Nix store path or zimfw built-in name)";
      };
      source = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "File to source (--source argument)";
      };
      fpath = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "fpath directory (--fpath argument)";
      };
      cachedInit = mkOption {
        type = types.nullOr (types.listOf types.str);
        default = null;
        description = "Command to generate init script. When set, path/source are auto-generated.";
      };
      name = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Module name for cachedInit cache directory. Defaults to basename of first command element.";
      };
    };
  };

  renderZmodule =
    mod:
    if builtins.isString mod then
      mod
    else if mod.cachedInit != null then
      let
        modName = if mod.name != null then mod.name else builtins.baseNameOf (builtins.head mod.cachedInit);
        script = cachedInitScript modName mod.cachedInit;
      in
      "${script}/share/zsh/cached-init/${modName} --source init.zsh"
    else
      "${mod.path}"
      + optionalString (mod.source != null) " --source ${mod.source}"
      + optionalString (mod.fpath != null) " --fpath ${mod.fpath}";

  # Only two valid formats:
  # 1. "$HOME/path/to/something"
  # 2. "path/to/something"
  cleanPath = path: if hasPrefix "$HOME/" path then removePrefix "$HOME/" path else path;

  zimHome = cleanPath cfg.zimDir;
  zimConfigFile = cleanPath cfg.zimConfig;

  assertions = [
    {
      assertion = !(hasPrefix "/" zimHome);
      message = "zimDir must be either relative or start with $HOME/ (got: ${cfg.zimDir})";
    }
    {
      assertion = !(hasPrefix "/" zimConfigFile);
      message = "zimConfig must be either relative or start with $HOME/ (got: ${cfg.zimConfig})";
    }
  ];

in
{
  options.programs.zsh.zimfw = {
    enable = mkEnableOption "Zim - ${pkgs.zimfw.meta.description}";

    zimDir = mkOption {
      type = types.str;
      default = ".zim";
      example = ".cache/zim";
      description = ''
        Path to Zim's home directory, relative to user's $HOME.
        Must be inside the user's home directory.
        Will be prefixed with $HOME/ automatically.
      '';
    };

    zimConfig = mkOption {
      type = types.str;
      default = ".zimrc";
      example = ".config/zsh/.zimrc";
      description = ''
        Path to Zim's configuration file (.zimrc), relative to user's $HOME.
        Must be inside the user's home directory.
        Will be prefixed with $HOME/ automatically.
      '';
    };

    zmodules = mkOption {
      default = [ ];
      type = types.listOf (types.either types.str zmoduleType);
      description = ''
        List of zimfw modules. Accepts strings (added to .zimrc verbatim) or
        structured attrsets with path/source/fpath/cachedInit fields.
      '';
    };

    initAfterZim = mkOption {
      default = "";
      type = types.lines;
      description = "Shell commands to run after Zim initialization.";
    };

  };

  config = mkIf cfg.enable {
    inherit assertions;

    home = {
      packages = [ pkgs.zimfw ];

      file.${zimConfigFile}.text = zimrc;
    };

    programs.zsh = {
      enableCompletion = mkForce false;
      historySubstringSearch.enable = mkForce false;

      sessionVariables = {
        ZIM_HOME = "$HOME/${zimHome}";
        ZIM_CONFIG_FILE = "$HOME/${zimConfigFile}";
      };

      initContent = lib.mkAfter ''
        # Here, not in .zimrc: zimfw reads that file only when it rebuilds init.zsh, and modules read these in every shell.
        zstyle ':zim:input' double-dot-expand yes
        zstyle ':completion::complete:*' cache-path '${completionsCacheDir}'
        zstyle ':zim:completion' dumpfile '${completionDumpFile}'

        # Download zimfw plugin manager if missing
        if [[ ! -e ''${ZIM_HOME}/zimfw.zsh ]]; then
          mkdir -p ''${ZIM_HOME}
          cp ${pkgs.zimfw}/zimfw.zsh ''${ZIM_HOME}/zimfw.zsh
        fi

        () {
          local -r stamp_file="''${ZIM_HOME}/.nix_stamp"
          if [[ ! -e ''${ZIM_HOME}/init.zsh || ! -e $stamp_file || "$(< $stamp_file)" != ${initStamp} ]]; then
            # RECORD THE STAMP ONLY ON SUCCESS. `zimfw init` returns non-zero when it cannot do the
            # work — no write permission to $ZIM_HOME, or a module fetch that failed — and writing
            # the stamp regardless made that permanent: init.zsh exists, the stamp matches, so every
            # later shell takes the fast path and the modules stay missing.
            if source ''${ZIM_HOME}/zimfw.zsh init -q; then
              print -r -- ${initStamp} >| $stamp_file
            else
              print -u2 "zimfw: init did not complete; modules may be missing (retrying next shell)."
            fi
          fi
        }

        mkdir -p "${completionsCacheDir}"

        # Initialize modules. Guarded: a failed init leaves no init.zsh, and sourcing a missing file
        # is the error the first terminal actually shows.
        [[ -e ''${ZIM_HOME}/init.zsh ]] && source ''${ZIM_HOME}/init.zsh

        # Post-Zim initialization hook
        ${cfg.initAfterZim}
      '';
    };
  };
}
