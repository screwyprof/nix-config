{
  inputs,
  self,
  ...
}:
let
  systemAdmin = "happygopher";
in
{
  flake.modules.darwin.system =
    {
      lib,
      ...
    }:
    {
      imports = [ inputs.nix-homebrew.darwinModules.nix-homebrew ];

      # Nixpkgs configuration
      nixpkgs.overlays = [ self.overlays.default ];
      nixpkgs.config.allowUnfree = true;

      # Exclude /nix/var/nix/profiles/default from PATH — it contains a stale
      # bootstrap Nix that conflicts with the declaratively managed nix from pkgs.nix
      environment.profiles = lib.mkForce [
        "/run/current-system/sw"
        "/etc/profiles/per-user/$USER" # Home-manager user packages
        "$HOME/.local/state/nix/profile" # `nix profile`: devbox, which updates without a system rebuild
      ];

      # System configuration
      system = {
        primaryUser = systemAdmin;
        stateVersion = 5;
        configurationRevision = self.rev or self.dirtyRev or null;
      };

      # Enable TouchID for sudo
      security.pam.services.sudo_local.touchIdAuth = true;

      # Nix configuration
      nix = {
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          # Not the admin user: any program running as a trusted user can feed Nix fake packages. Add caches below.
          trusted-users = [ "root" ];
          download-buffer-size = 100000000;
          warn-dirty = false;
          use-xdg-base-directories = true;

          # Performance optimizations
          build-timeout = 3600;
          connect-timeout = 5;

          # Additional substitutes for faster builds
          substituters = [
            "https://nix-community.cachix.org"
          ];
          trusted-public-keys = [
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
          ];
        };

        gc = {
          automatic = true;
          interval = {
            Weekday = 0;
            Hour = 0;
            Minute = 0;
          };
          options = "--delete-older-than 30d --max-freed 8G";
        };

        optimise = {
          automatic = true;
        };
      };

      # Keep at most three system generations. Runs just before nix.gc, so that can free the rest.
      launchd.daemons.nix-gc-system-profiles = {
        command = "/bin/sh -c '/nix/var/nix/profiles/system/sw/bin/nix-env --delete-generations +3 --profile /nix/var/nix/profiles/system'";
        serviceConfig = {
          RunAtLoad = false;
          StartCalendarInterval = [
            {
              Weekday = 6;
              Hour = 23;
              Minute = 55;
            }
          ];
        };
      };

      # Nix-homebrew integration
      nix-homebrew = {
        enable = true;
        mutableTaps = false;
        user = lib.mkDefault systemAdmin;
        taps = {
          # These are directory names. brew ignores a tap without the `homebrew-`, and takes the newest from its API.
          "homebrew/homebrew-core" = inputs.homebrew-core;
          "homebrew/homebrew-cask" = inputs.homebrew-cask;
        };
      };

      # Common Homebrew configuration for all macOS hosts
      homebrew = {
        enable = true;

        # brew's own names for the two taps above. `zap` untaps what is missing here, and its apps go with the tap.
        taps = [
          "homebrew/core"
          "homebrew/cask"
        ];

        onActivation = {
          cleanup = "zap";
          # brew drops the cached sudo login before it first needs root, so such an upgrade asks for the password again.
          # Most of these apps update themselves; `brew upgrade` and the App Store do the rest.
          upgrade = false;
        };

        caskArgs = {
          appdir = "~/Applications";
          require_sha = false;
        };

        casks = [
          "anydesk"
          "bitwarden"
          "crossover"
          "google-chrome"
          "firefox"
          "iterm2"
          "jetbrains-toolbox"
          "parallels"
          "tableplus"
        ];

        brews = [
          "mas"
        ];

        masApps = {
          "Bear" = 1091189122;
          "Noir" = 1592917505;
          "AdGuard for Safari" = 1440147259;
        };
      };
    };
}
