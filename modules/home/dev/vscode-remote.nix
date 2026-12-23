{ lib, ... }:
let
  # Maintained by `vscode-pin` (dev shell). Upgrade order — servers before the Mac: DECISIONS 012.
  pins = import ./_vscode-pins.nix;

  platforms = {
    aarch64-linux = {
      server = "server-linux-arm64";
      cli = "cli-alpine-arm64";
    };
    x86_64-linux = {
      server = "server-linux-x64";
      cli = "cli-alpine-x64";
    };
  };

  # The fleet is aarch64-linux.
  fleet = platforms.aarch64-linux;

  hasHashes = plat: pin: pin.hashes ? ${plat.server} && pin.hashes ? ${plat.cli};
in
{
  flake.lib = {
    vscodePlacedCommits = map (pin: pin.commit) (builtins.filter (hasHashes fleet) pins);

    # What `vscode-pin` hashes — one list, so the tool cannot pin artifacts the module never looks up.
    vscodeFleetArtifacts = builtins.attrValues fleet;

    # Remote-SSH downloads ~635MB of server into every home it connects to, and its install gates are existence
    # checks (`[ -f "$CLI_PATH" ]` for the CLI, `target_dir.exists()` for the server) — so placing both from the store
    # suppresses the download, one copy shared by all homes.
    #
    # The commits are declared rather than `pkgs.vscode.rev`: a server must match the Mac's client, and a cage home
    # is evaluated with its session's nixpkgs, which can carry any VS Code. The Mac's `dev-vscode` asserts its client
    # is among `vscodePlacedCommits`.
    #
    # A pin without this platform's hashes is not placed, wrapper included, and VS Code downloads as usual: the
    # worst case is losing the optimisation, never a broken editor.
    vscodeRemote =
      pkgs:
      let
        inherit (pkgs.stdenv.hostPlatform) system;

        plat =
          platforms.${system}
            or (throw "vscodeRemote: no remote-server artifacts for ${system} (linux hosts only)");

        fetch =
          pin: artifact:
          pkgs.fetchurl {
            url = "https://update.code.visualstudio.com/commit:${pin.commit}/${artifact}/stable";
            hash = pin.hashes.${artifact};
          };

        # `runCommand` runs no fixup phase: the binaries stay as shipped and run via nix-ld, like downloaded copies —
        # patching them would change the bytes the client negotiated for.
        unpack =
          pin: name: artifact: extra:
          pkgs.runCommand "vscode-${name}-${pin.commit}" {
            src = fetch pin artifact;
            nativeBuildInputs = [ pkgs.gnutar ];
          } extra;

        # `$CLI_PATH` is the raw CLI. Before 1.147.0 its `command-shell` started an "agent host" supervisor that
        # fetched its own ~635MB server at channel-latest into every home, which a null-route wrapper here used to
        # block (microsoft/vscode#328397). 1.147.0 removed that spawn (microsoft/vscode#347743); measured on 1.150.0
        # with the raw CLI and open egress, a Remote-SSH connect downloads nothing. An older pin would bring the
        # download back, so it fails evaluation instead.
        forPin =
          pin:
          assert lib.assertMsg (lib.versionAtLeast pin.version "1.147.0") (
            "vscodeRemote: pin ${pin.version} predates 1.147.0, whose CLI downloads a second agent-host server "
            + "per home (microsoft/vscode#328397)"
          );
          let
            rev = pin.commit;
          in
          rec {
            # The layout check is load-bearing: `--strip-components=1` on a flat tarball exits 0 with nothing kept,
            # and the CLI only tests that the parent dir exists, so a wrong tree would never be re-downloaded.
            server = unpack pin "server" plat.server ''
              mkdir -p "$out"
              tar -xf "$src" -C "$out" --strip-components=1
              for f in product.json node bin/code-server out/server-main.js; do
                [ -e "$out/$f" ] || { echo "vscodeRemote: unpacked server has no $f — artifact layout changed" >&2; exit 1; }
              done
            '';

            cli = unpack pin "cli" plat.cli ''
              mkdir -p "$TMPDIR/x"
              tar -xf "$src" -C "$TMPDIR/x"
              [ -f "$TMPDIR/x/code" ] || { echo "vscodeRemote: cli tarball has no ./code — artifact layout changed" >&2; exit 1; }
              install -Dm755 "$TMPDIR/x/code" "$out"
            '';

            # `force`: home-manager's `checkLinkTargets` aborts the whole activation on a real file at a managed path.
            # Any home that connected before has one, and so does one where `code prune` removed the link and
            # Remote-SSH re-downloaded — so this is needed on every switch, not just the first.
            files = {
              ".vscode-server/code-${rev}" = {
                source = cli;
                force = true;
              };
              ".vscode-server/cli/servers/Stable-${rev}/server" = {
                source = server;
                force = true;
              };
            };

          };

        unhashed = builtins.filter (pin: !hasHashes plat pin) pins;
        # Warn, never throw: this sits under `home.file`, so a throw makes the whole home unbuildable — shell and editor
        # included, on the machine you would fix it from.
        warnUnhashed =
          pin:
          lib.warn ''
            vscodeRemote: VS Code ${pin.version} (${pin.commit}) has no ${system} hashes, so it is not placed and
            Remote-SSH will download it (~635MB per home). Run `vscode-pin` in nix-config's dev shell.
          '';
      in
      {
        # `unionOfDisjoint`: a commit pinned twice is an eval error, not a silent last-one-wins.
        serverFiles = lib.foldr warnUnhashed (lib.foldl' lib.attrsets.unionOfDisjoint { } (
          map (pin: (forPin pin).files) (builtins.filter (hasHashes plat) pins)
        )) unhashed;
      };
  };
}
