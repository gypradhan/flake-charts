# Packages flake-charts as reusable flake-parts modules.
#
# Public entrypoints:
#   * flakeModules.core                   — schema + class registry + engines;
#                                            auto-adopts inputs.catalog if present
#   * flakeModules.defaultCatalogConsumer — requires and adopts inputs.catalog
#
# Class files are auto-discovered from ./classes: adding a class file ships it
# with no hand-maintained list.
{ lib, ... }:
let
  adoptDefaultCatalog = { required }: { inputs, ... }:
    let
      hasCatalog = inputs ? catalog;
      catalog =
        if hasCatalog then inputs.catalog
        else if required then
          throw "flake-charts: flakeModules.defaultCatalogConsumer requires a flake input named 'catalog'"
        else null;
    in
    lib.mkIf (required || hasCatalog) {
      flake.components = catalog.components or
        (throw "flake-charts: default catalog input requires inputs.catalog.components");
      flake.profiles = catalog.profiles or
        (throw "flake-charts: default catalog input requires inputs.catalog.profiles");
    };
in
{
  flake.flakeModules.core = {
    imports = [
      ./schema.nix
      ./pkgs-policy.nix
      (adoptDefaultCatalog { required = false; })
    ] ++ map (name: ./classes + "/${name}")
      (lib.attrNames (lib.filterAttrs
        (name: type: type == "regular" && lib.hasSuffix ".nix" name)
        (builtins.readDir ./classes)));
  };

  flake.flakeModules.defaultCatalogConsumer = adoptDefaultCatalog { required = true; };
}
