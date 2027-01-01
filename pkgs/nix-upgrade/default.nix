{
  writeShellApplication,
  bats,
  gitMinimal,
  jq,
  nix-flake-update,
}:

writeShellApplication {
  name = "nix-upgrade";
  text = builtins.readFile ./nix-upgrade.sh;
  runtimeInputs = [
    jq
    nix-flake-update
  ];
  derivationArgs = {
    nativeBuildInputs = [
      bats
      gitMinimal
      nix-flake-update
    ];
    postCheck = ''
      NIX_UPGRADE=$target bats ${./nix-upgrade.bats}
    '';
  };
}
