# Packages flake-charts as reusable flake-parts modules.
#
# Public entrypoints:
#   * flakeModules.core              — schema + class registry + engines
#   * flakeModules.recommendedChecks — optional generic smoke checks for a
#                                      consumer flake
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

  flake.flakeModules.recommendedChecks = {
    imports = [ ./recommended-checks.nix ];
  };
}
