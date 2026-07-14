{ ... }:
{
  flake.components.nixos."<component-name>" = { pkgs, ... }: {
    environment.systemPackages = [
      # pkgs.git
    ];
  };
}
