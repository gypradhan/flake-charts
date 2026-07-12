# Profile-owned package policy — framework machinery only; the policy itself
# lives in catalog profiles, never here and never in components.
#
# The model:
#   * class modules (profiles, mainly) may set
#       framework.pkgs.config    (attrset merged into nixpkgs config, e.g. allowUnfree)
#       framework.pkgs.overlays  (list of nixpkgs overlays)
#   * components only consume pkgs; they never set policy;
#   * instances opt into policy by choosing profiles — no consumer-global
#     package-policy file exists or is needed.
#
# Delivery differs by class kind:
#   * nixos/darwin already build pkgs through their own module system — the
#     `nixpkgsBridge` module lowers framework.pkgs.* into the normal
#     nixpkgs.config / nixpkgs.overlays options (never nixpkgs.pkgs, so
#     nixpkgs.hostPlatform and per-host nixpkgs settings keep working);
#   * devshell/home import nixpkgs before any module can speak — those classes
#     run a two-pass eval: pass 1 evaluates the instance's modules with a
#     bootstrap pkgs and forces only config.framework.pkgs (laziness makes
#     this cheap: no package list is ever forced against the bootstrap),
#     pass 2 re-evaluates with the policy-applied pkgs.
#
# Merge semantics are the module system's own: overlays concatenate, config
# attrs merge, equal-priority scalar conflicts throw. Broad/base profiles
# should therefore set policy with lib.mkDefault; a plain assignment is the
# deliberate "this profile insists" form.
#
# Two-pass contract: policy must not close over the module argument `pkgs`,
# because pass 1 supplies bootstrap pkgs. Config is plain nixpkgs policy data;
# overlays derive packages from their own `final` / `prev` arguments. This is
# documented and linted for shipped components, not runtime-enforced: a
# sentinel pkgs value would risk eagerly breaking otherwise-valid lazy modules.
{ lib, config, inputs, ... }:

let
  inherit (lib) mkOption types;

  policyOptionsModule = { lib, ... }: {
    options.framework.pkgs = {
      config = lib.mkOption {
        type = lib.types.attrsOf lib.types.raw;
        default = { };
        description = "Package-independent nixpkgs config used for the final import (e.g. allowUnfree). Must not close over module-level pkgs. Attrs merge across profiles; scalar conflicts throw.";
      };
      overlays = lib.mkOption {
        type = lib.types.listOf lib.types.raw;
        default = [ ];
        description = "nixpkgs overlays for the final package set. Overlays must derive packages from final/prev, not close over module-level pkgs. Lists concatenate across profiles.";
      };
    };
  };

  # One plain nixpkgs import per system, shared by every pass-1 eval and by
  # every instance whose collected policy is empty. genAttrs laziness is the
  # memoization.
  bootstrapPkgs = lib.genAttrs
    (lib.unique (lib.concatMap (c: c.systems) (lib.attrValues config.framework.classes)))
    (system: import inputs.nixpkgs { inherit system; });
in
{
  options.framework.lib = mkOption {
    type = types.attrsOf types.raw;
    default = { };
    internal = true;
    description = "Framework-internal helpers for class builders. Not consumer API.";
  };

  config.framework.lib.pkgsPolicy = {
    optionsModule = policyOptionsModule;

    bootstrapPkgsFor = system:
      bootstrapPkgs.${system} or (import inputs.nixpkgs { inherit system; });

    # policy = a forced config.framework.pkgs value from a pass-1 eval.
    pkgsFor = system: policy:
      if policy.config == { } && policy.overlays == [ ]
      then bootstrapPkgs.${system} or (import inputs.nixpkgs { inherit system; })
      else import inputs.nixpkgs {
        inherit system;
        config = policy.config;
        overlays = policy.overlays;
      };

    # Appended to every nixos/darwin host build: declares the same options and
    # lowers them through the platform's own nixpkgs machinery.
    nixpkgsBridge = { config, lib, ... }: {
      imports = [ policyOptionsModule ];
      config.nixpkgs = {
        config = config.framework.pkgs.config;
        overlays = config.framework.pkgs.overlays;
      };
    };
  };
}
