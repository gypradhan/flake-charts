# Registers the "nixos" output class. Adding an output type is one small file.
# The nixpkgsBridge lowers profile-owned framework.pkgs.* policy into the
# host's normal nixpkgs.config / nixpkgs.overlays options.
{ inputs, config, ... }:
{
  framework.classes.nixos = {
    systems = [ "x86_64-linux" "aarch64-linux" ];
    outputAttr = "nixosConfigurations";
    perSystemOutput = false; # host-style: <name>, or "<name>@<system>" when fanned out
    mkInstance = { system, modules, ... }:
      inputs.nixpkgs.lib.nixosSystem {
        modules = modules ++ [
          config.framework.lib.pkgsPolicy.nixpkgsBridge
          { nixpkgs.hostPlatform = system; }
        ];
        specialArgs = { inherit inputs; };
      };
  };
}
