{ config, ... }:
{
  flake.profiles.darwin."<profile-name>" = { ... }: {
    imports = [
      # config.flake.components.darwin."<component-name>"
    ];
  };
}
