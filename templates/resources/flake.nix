{
  description = "flake-charts resources";

  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    catalog.url = "git+ssh://git@github.com/<owner>/<catalog>.git?dir=nix";
    catalog.inputs.flake-charts.follows = "flake-charts";

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-parts.follows = "flake-charts/flake-parts";
    import-tree.follows = "flake-charts/import-tree";

    nix-darwin.url = "github:LnL7/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
        (inputs.import-tree ./hosts)
        (inputs.import-tree ./homes)
        (inputs.import-tree ./users)
        (inputs.import-tree ./dev-shells)
      ];
    };
}
