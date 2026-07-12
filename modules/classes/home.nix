# Registers the "home" output class. Homes are standalone: they are their own
# deployable outputs, activated with `home-manager switch --flake .#<name>` by
# the person or CI/CD, never inside a host build.
#
# The class is named for the resource ("home"), not the backend library that
# implements it (Home Manager) — the framework API models resources. The
# flake output stays the conventional `homeConfigurations` so the home-manager
# CLI finds it.
#
# moduleNamespace: home profiles stay under flake.profiles.homeManager.* because
# flake-charts tags each profile with _class = <attr>, and home-manager's
# evalModules requires class "homeManager". That tag check is a safety feature
# (a home module can't be imported into a nixos host by accident), so we keep it
# and map the public class name onto the namespace.
#
# Identity convention: the instance name is the username, injected as
# mkDefault so an instance whose name differs from the local login overrides it
# in one line of tier-3 values. home.stateVersion stays owned by the home
# modules (a property of the home's history, not of where it runs).
{ inputs, lib, config, ... }:
{
  # flake-parts only declares an option for `flake.nixosConfigurations`; a class
  # whose outputAttr has no declaration must bring it, or two instances (or one
  # multi-system fan-out) produce multiple un-mergeable definitions. Same
  # lazyAttrsOf raw shape flake-parts uses.
  options.flake.homeConfigurations = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "Instantiated Home Manager configurations. Used by `home-manager switch --flake`.";
  };

  config.framework.classes.home = {
    moduleNamespace = "homeManager";
    systems = [ "x86_64-linux" "aarch64-darwin" ];
    outputAttr = "homeConfigurations";
    perSystemOutput = false;
    # Package policy: Home Manager imports pkgs directly, so this class
    # runs the framework's two-pass eval — pass 1 against the shared bootstrap
    # pkgs, forcing only config.framework.pkgs (profile-owned policy, lazily
    # cheap); pass 2 is the real configuration with the policy-applied pkgs.
    mkInstance = { name, system, modules, ... }:
      let
        pol = config.framework.lib.pkgsPolicy;
        evalWith = pkgs: inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = modules ++ [
            pol.optionsModule
            ({ lib, ... }: {
              home.username = lib.mkDefault name;
              home.homeDirectory = lib.mkDefault
                (if lib.hasSuffix "darwin" system then "/Users/${name}" else "/home/${name}");
            })
          ];
          extraSpecialArgs = { inherit inputs; };
        };
        policy = (evalWith (pol.bootstrapPkgsFor system)).config.framework.pkgs;
      in
      evalWith (pol.pkgsFor system policy);
  };
}
