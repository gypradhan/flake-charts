# Registers the "user" aggregate class. Users are not deployable outputs; each
# instance contributes account fragments into every matching nixos/darwin
# host. All user-domain knowledge lives here; the engine only moves opaque
# module lists.
#
# Each contribution is one isolated lib.evalModules over the user's modules
# (profiles + person) with `userName` as a specialArg — the devshell-class
# pattern. Only pre-baked, name-disambiguated fragments (users.users.alice...)
# reach the host eval, so multiple users on one host cannot collide by
# construction. Instance `values` joins this eval, so tier-3 overrides beat
# profile mkDefaults by priority, exactly as everywhere else.
#
# There is deliberately no home option and no Home Manager wiring:
# homes are standalone outputs; the user class contributes accounts, nothing else.
{ inputs, lib, ... }:
{
  framework.classes.user = {
    aggregateInto = [ "nixos" "darwin" ];
    mkContribution = { name, targetClass, modules, values, ... }:
      let
        # Full-power per-target fragments. nullOr lets the engine hard-error on
        # a platform the user never defined. Do NOT assign null explicitly —
        # mixing null and non-null definitions is a type error by design.
        wrapperSchema = { lib, ... }: {
          options = {
            nixos = lib.mkOption {
              type = lib.types.nullOr lib.types.deferredModule;
              default = null;
            };
            darwin = lib.mkOption {
              type = lib.types.nullOr lib.types.deferredModule;
              default = null;
            };
          };
        };
        eval = lib.evalModules {
          class = "user";
          specialArgs = { userName = name; inherit inputs; };
          modules = modules ++ [ values wrapperSchema ];
        };
        fragment = eval.config.${targetClass};
      in
      if fragment == null then
        throw "framework: user '${name}' matched a ${targetClass} host but defines no ${targetClass} fragment — add one or narrow its targets"
      else
        [ fragment ];
  };
}
