# dev-containers-shell ASPECT — the docker/compose SHELL UX, and nothing else: aliases + two helper
# functions. No packages, deliberately.
#
# In a devbox cage `docker` comes from the cage's own container capability, a wrapper over rootless podman
# plus a compose argv router. A home-manager `pkgs.docker` would land earlier on PATH than that shim and
# give the occupant a Moby client with no daemon to reach.
{
  flake.modules.homeManager.dev-containers-shell =
    { lib, ... }:
    {
      programs.zsh = {
        shellAliases = {
          dcp = "docker compose pull";
          dcps = "docker compose ps";
          dcu = "docker compose up -d";
          dcd = "docker compose down --remove-orphans";
          dcr = "docker compose restart";
          dclf = "docker compose logs -f";
          dlf = "docker logs -f";
          dcuf = "docker compose up --build --force-recreate --no-deps -d";
          dcs = "docker compose stop";
          drac = "docker container prune";
          drav = "docker volume prune";
          dra = "docker system prune --volumes";
        };

        initContent = lib.mkAfter ''
          # Docker helper functions
          docker-rm-containers() {
            local -a ids=(''${(f)"$(docker ps -aq)"})
            (( ''${#ids} )) && docker stop $ids && docker rm $ids
          }

          docker-rm-all() {
            docker-rm-containers
            docker network prune -f
            local -a dangling=(''${(f)"$(docker images --filter dangling=true -qa)"})
            (( ''${#dangling} )) && docker rmi -f $dangling
            local -a volumes=(''${(f)"$(docker volume ls --filter dangling=true -q)"})
            (( ''${#volumes} )) && docker volume rm $volumes
            local -a all_images=(''${(f)"$(docker images -qa)"})
            (( ''${#all_images} )) && docker rmi -f $all_images
          }
        '';
      };
    };
}
