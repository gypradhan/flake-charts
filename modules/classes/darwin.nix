# Registers the "darwin" output class. The nixpkgsBridge lowers profile-owned
# framework.pkgs.* policy into nix-darwin's normal nixpkgs options.
{ inputs, lib, config, ... }:
{
  # flake-parts only declares an option for `flake.nixosConfigurations`; a class
  # whose outputAttr has no declaration must bring it, or two instances (or one
  # multi-system fan-out) produce multiple un-mergeable definitions.
  options.flake.darwinConfigurations = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "Instantiated nix-darwin configurations. Used by `darwin-rebuild`.";
  };

  config.framework.classes.darwin = {
    systems = [ "aarch64-darwin" "x86_64-darwin" ];
    outputAttr = "darwinConfigurations";
    perSystemOutput = false;
    mkInstance = { system, modules, ... }:
      inputs.nix-darwin.lib.darwinSystem {
        modules = modules ++ [
          config.framework.lib.pkgsPolicy.nixpkgsBridge
          { nixpkgs.hostPlatform = system; }
        ];
        specialArgs = { inherit inputs; };
      };
  };
}
