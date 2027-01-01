{
  description = "Terminal color theming module for Home Manager";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

  outputs = _: {
    homeManagerModules.themes = import ./.;
    homeManagerModules.default = import ./.;
  };
}
