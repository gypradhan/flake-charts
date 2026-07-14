{ ... }:
{
  flake.components.homeManager."<component-name>" = { pkgs, ... }: {
    home.packages = [
      # pkgs.git
    ];
  };
}
