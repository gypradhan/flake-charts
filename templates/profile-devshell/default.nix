{ config, ... }:
{
  flake.profiles.devshell."<profile-name>" = { ... }: {
    imports = [
      # config.flake.components.devshell."<component-name>"
    ];
  };
}
