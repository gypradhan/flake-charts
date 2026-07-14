{ config, ... }:
{
  flake.profiles.homeManager."<profile-name>" = { ... }: {
    imports = [
      # config.flake.components.homeManager."<component-name>"
    ];
  };
}
