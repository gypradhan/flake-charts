{ ... }:
{
  flake.components.devshell."<component-name>" = { pkgs, ... }: {
    packages = [
      # pkgs.git
    ];

    shellHook = ''
      # echo "entering <component-name>"
    '';
  };
}
