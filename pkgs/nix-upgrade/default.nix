{
  writeShellApplication,
  bats,
  gitMinimal,
  jq,
}:

writeShellApplication {
  name = "nix-upgrade";
  text = builtins.readFile ./nix-upgrade.sh;
  runtimeInputs = [ jq ];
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
