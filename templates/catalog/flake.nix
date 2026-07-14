{
  description = "flake-charts catalog";

  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    flake-parts.follows = "flake-charts/flake-parts";
    import-tree.follows = "flake-charts/import-tree";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
        (inputs.import-tree ./components)
        (inputs.import-tree ./profiles)
      ];
    };
}
