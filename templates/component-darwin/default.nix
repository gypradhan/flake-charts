{ ... }:
{
  flake.components.darwin."<component-name>" = { pkgs, ... }: {
    environment.systemPackages = [
      # pkgs.git
    ];
  };
}
