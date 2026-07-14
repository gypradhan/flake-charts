{
  description = "Class-based framework for Nix flakes: reusable components, instantiable profiles, concrete instances";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";

    import-tree.url = "github:vic/import-tree";

    nix-darwin.url = "github:LnL7/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      imports = [
        ./modules/export.nix
        ./tests/checks.nix
      ];

      flake.templates = {
        catalog = {
          path = ./templates/catalog;
          description = "flake-charts catalog flake with components and profiles directories";
        };
        resources = {
          path = ./templates/resources;
          description = "flake-charts resources flake that consumes a default catalog input";
        };
        standalone-devshell = {
          path = ./templates/standalone-devshell;
          description = "minimal standalone catalog-backed dev shell flake";
        };

        component-devshell = {
          path = ./templates/component-devshell;
          description = "catalog component template for the devshell class";
        };
        component-nixos = {
          path = ./templates/component-nixos;
          description = "catalog component template for the nixos class";
        };
        component-darwin = {
          path = ./templates/component-darwin;
          description = "catalog component template for the darwin class";
        };
        component-homeManager = {
          path = ./templates/component-homeManager;
          description = "catalog component template for the homeManager namespace";
        };
        component-user = {
          path = ./templates/component-user;
          description = "catalog component template for the user aggregate class";
        };

        profile-devshell = {
          path = ./templates/profile-devshell;
          description = "catalog profile template for the devshell class";
        };
        profile-nixos = {
          path = ./templates/profile-nixos;
          description = "catalog profile template for the nixos class";
        };
        profile-darwin = {
          path = ./templates/profile-darwin;
          description = "catalog profile template for the darwin class";
        };
        profile-homeManager = {
          path = ./templates/profile-homeManager;
          description = "catalog profile template for the homeManager namespace";
        };
        profile-user = {
          path = ./templates/profile-user;
          description = "catalog profile template for the user aggregate class";
        };

        instance-devshell = {
          path = ./templates/instance-devshell;
          description = "resources instance template for a devshell output";
        };
        instance-nixos = {
          path = ./templates/instance-nixos;
          description = "resources instance template for a NixOS host output";
        };
        instance-darwin = {
          path = ./templates/instance-darwin;
          description = "resources instance template for a nix-darwin host output";
        };
        instance-home = {
          path = ./templates/instance-home;
          description = "resources instance template for a standalone Home Manager output";
        };
        instance-user = {
          path = ./templates/instance-user;
          description = "resources instance template for a user aggregate";
        };
      };
    };
}
