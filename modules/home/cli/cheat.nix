{
  flake.modules.homeManager.cli-cheat =
    { pkgs, ... }:
    let
      cheatsheets = pkgs.fetchFromGitHub {
        owner = "cheat";
        repo = "cheatsheets";
        rev = "36bdb99dcfadde210503d8c2dcf94b34ee950e1d";
        sha256 = "sha256-Afv0rPlYTCsyWvYx8UObKs6Me8IOH5Cv5u4fO38J8ns=";
      };
    in
    {
      home = {
        packages = [ pkgs.cheat ];

        sessionVariables = {
          CHEAT_USE_FZF = "true";
        };

        file = {
          ".config/cheat/conf.yml".text = ''
            editor: vim
            colorize: true
            style: dracula
            cheatpaths:
              - name: personal
                path: ~/.config/cheat/cheatsheets
                tags: [ personal ]
                readonly: false

              - name: community
                path: ${cheatsheets}
                tags: [ community ]
                readonly: true
          '';

          ".config/cheat/cheatsheets/.keep".text = "";
        };
      };
    };
}
