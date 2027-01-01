{
  writeShellApplication,
  bats,
  gitMinimal,
}:

writeShellApplication {
  name = "nix-upgrade";
  text = builtins.readFile ./nix-upgrade.sh;
  derivationArgs = {
    nativeBuildInputs = [
      bats
      gitMinimal
    ];
    postCheck = ''
      NIX_UPGRADE=$target bats ${./nix-upgrade.bats}
    '';
  };
}
