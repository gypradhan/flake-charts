{ lib, config, ... }:
let
  flk = config.flake;
  forceAttrs = attrs: builtins.deepSeq (lib.attrNames attrs) true;
  forcePerSystemAttrs = attrs:
    builtins.deepSeq (lib.mapAttrs (_: inner: lib.attrNames inner) attrs) true;
  reportOk =
    if flk ? frameworkReport
    then builtins.deepSeq flk.frameworkReport true
    else true;
  outputsOk =
    forceAttrs (flk.nixosConfigurations or { })
    && forceAttrs (flk.darwinConfigurations or { })
    && forceAttrs (flk.homeConfigurations or { })
    && forcePerSystemAttrs (flk.devShells or { });
  result =
    if reportOk && outputsOk
    then "flake-charts smoke checks passed"
    else throw "flake-charts smoke checks failed";
in
{
  perSystem = { pkgs, ... }: {
    checks.flake-charts-smoke =
      pkgs.runCommand "flake-charts-smoke" { inherit result; } ''
        echo "$result" > "$out"
      '';
  };
}
