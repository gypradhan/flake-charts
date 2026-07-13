# Packages flake-charts as reusable flake-parts modules.
#
# Public entrypoints:
#   * flakeModules.core                   — schema + class registry + engines
#   * flakeModules.defaultCatalogConsumer — adopts inputs.catalog exports
#
# Class files are auto-discovered from ./classes: adding a class file ships it
# with no hand-maintained list.
{ lib, ... }:
{
  flake.flakeModules.core = {
    imports = [ ./schema.nix ./pkgs-policy.nix ] ++ map (name: ./classes + "/${name}")
      (lib.attrNames (lib.filterAttrs
        (name: type: type == "regular" && lib.hasSuffix ".nix" name)
        (builtins.readDir ./classes)));
  };

  flake.flakeModules.defaultCatalogConsumer = { inputs, ... }:
    let
      catalog = inputs.catalog or
        (throw "flake-charts: flakeModules.defaultCatalogConsumer requires a flake input named 'catalog'");
    in
    {
      flake.components = catalog.components or
        (throw "flake-charts: flakeModules.defaultCatalogConsumer requires inputs.catalog.components");
      flake.profiles = catalog.profiles or
        (throw "flake-charts: flakeModules.defaultCatalogConsumer requires inputs.catalog.profiles");
    };
}
