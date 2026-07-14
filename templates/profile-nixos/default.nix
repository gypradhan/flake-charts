{ config, ... }:
{
  flake.profiles.nixos."<profile-name>" = { ... }: {
    imports = [
      # config.flake.components.nixos."<component-name>"
    ];
  };
}
