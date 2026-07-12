# A single-class component: node tooling, devshell only.
{ ... }:
{
  flake.components.devshell.node = { config, pkgs, lib, ... }: {
    options.settings.node.greeting = lib.mkOption {
      type = lib.types.str;
      default = "node ready"; # tier 1
    };
    config = {
      packages = [ pkgs.nodejs ];
      shellHook = ''
        echo "node -> ${config.settings.node.greeting} ($(node --version))"
      '';
    };
  };
}
