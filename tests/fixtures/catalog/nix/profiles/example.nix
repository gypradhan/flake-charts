# A profile: mechanically identical to a component (writes flake.profiles.<class>.<name>),
# but its body is `imports = [ ...other modules... ]` — it bundles components and
# references them by namespace (config.flake.components.<class>.<component>), never by path.
#
# It also sets policy values via lib.mkDefault — tier 2 of the values model. These
# beat component defaults but yield to instance overrides.
#
# Package policy is profile-owned: a profile may set framework.pkgs.config
# and framework.pkgs.overlays; the framework delivers them to every class
# (two-pass eval for devshell/home, the nixpkgs bridge for nixos/darwin).
# Components (git, node, *-base) only consume pkgs — they never set policy.
# Broad profiles set policy with mkDefault; plain assignment is the deliberate
# "this profile insists" form (equal-priority conflicts between profiles throw).
# Each profile below also consumes its own policy (pkgs.policy-marker), which
# is what the checks assert end to end.
{ lib, config, ... }:
let
  # Demonstration overlay: a marker package the checks look for. A real org
  # profile would pin tools, patch packages, or inject a stable set here.
  policyOverlay = final: prev: {
    policy-marker = prev.writeText "policy-marker" "ok";
  };
in
{
  flake.profiles.devshell.example = { pkgs, ... }: {
    imports = [
      config.flake.components.devshell.git
      config.flake.components.devshell.node
    ];
    framework.pkgs.overlays = [ policyOverlay ];
    framework.pkgs.config.allowUnfree = lib.mkDefault true; # tier 2 policy
    settings.git.userName = lib.mkDefault "team-policy";    # tier 2
    packages = [ pkgs.policy-marker ];
  };

  flake.profiles.nixos.example = { pkgs, ... }: {
    imports = [
      config.flake.components.nixos.git
      config.flake.components.nixos.vm-base
    ];
    framework.pkgs.overlays = [ policyOverlay ];
    framework.pkgs.config.allowUnfree = lib.mkDefault true;
    settings.git.userName = lib.mkDefault "team-policy";
    environment.etc."policy-marker".source = pkgs.policy-marker;
  };

  flake.profiles.darwin.example = { pkgs, ... }: {
    imports = [
      config.flake.components.darwin.git
      config.flake.components.darwin.darwin-base
    ];
    framework.pkgs.overlays = [ policyOverlay ];
    framework.pkgs.config.allowUnfree = lib.mkDefault true;
    settings.git.userName = lib.mkDefault "team-policy";
    environment.etc."policy-marker".source = pkgs.policy-marker;
  };

  flake.profiles.homeManager.example = { pkgs, ... }: {
    imports = [
      config.flake.components.homeManager.git
      config.flake.components.homeManager.home-base
    ];
    framework.pkgs.overlays = [ policyOverlay ];
    framework.pkgs.config.allowUnfree = lib.mkDefault true;
    settings.git.userName = lib.mkDefault "team-policy";
    home.packages = [ pkgs.policy-marker ];
  };
}
