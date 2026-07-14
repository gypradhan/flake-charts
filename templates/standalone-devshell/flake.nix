{
  description = "standalone flake-charts dev shell";

  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    catalog.url = "git+ssh://git@github.com/<owner>/<catalog>.git?dir=nix";

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-parts.follows = "flake-charts/flake-parts";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
      ];

      flake.instances.devshell."<instance-name>" = {
        profiles = "<profile-name>";
        systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
        values = { };
      };
    };
}
