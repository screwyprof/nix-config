{
  flake.modules.homeManager.core-vim =
    { pkgs, lib, ... }:
    {
      home.activation.vimDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p ~/.vim/{backup,swap,undo}
      '';

      programs.vim = {
        enable = true;
        defaultEditor = true;
        # vim-full adds GTK, X11, Python and Ruby: some 230 MB that a remote home cannot use.
        packageConfigurable = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.vim-full else pkgs.vim;

        settings = {
          background = "dark";
          number = true;
          relativenumber = false;
          expandtab = true;
          shiftwidth = 2;
          tabstop = 2;
          copyindent = true;
          ignorecase = true;
          smartcase = true;
          history = 1000;
          backupdir = [ "~/.vim/backup" ];
          directory = [ "~/.vim/swap" ];
          undodir = [ "~/.vim/undo" ];
        };

        plugins = with pkgs.vimPlugins; [
          dracula-vim
          vim-airline
          vim-airline-themes
        ];

        extraConfig = ''
          syntax on
          set t_Co=256
          set noshowmode
          set backspace=indent,eol,start

          colorscheme dracula

          " Airline configuration
          let g:airline_theme='deus'
          let g:airline_powerline_fonts = 1
        '';
      };
    };
}
