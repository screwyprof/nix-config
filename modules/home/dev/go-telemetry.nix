{
  # What `go telemetry off` writes. The default uploads nothing either, but counts on disk. Go reads the mode only from
  # this file, not from the environment.
  flake.modules.homeManager.dev-go-telemetry =
    { config, pkgs, ... }:
    let
      configDir =
        if pkgs.stdenv.hostPlatform.isDarwin then
          "${config.home.homeDirectory}/Library/Application Support"
        else
          config.xdg.configHome;
    in
    {
      home.file."${configDir}/go/telemetry/mode".text = "off";
    };
}
