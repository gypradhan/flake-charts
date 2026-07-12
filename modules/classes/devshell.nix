# Registers a custom "devshell" output class. There is no upstream module system
# for dev shells, so this class brings its own tiny schema (packages + shellHook)
# and evaluates the instance's modules with lib.evalModules. This is the template
# for adding any brand-new output type in ~20 lines.
#
# Package policy: this class imports nixpkgs itself, so it runs the
# framework's two-pass eval. Pass 1 evaluates the modules against a shared
# bootstrap pkgs and forces only config.framework.pkgs (profile-owned policy);
# pass 2 re-evaluates with the policy-applied pkgs. Laziness keeps pass 1
# cheap: nothing package-shaped is ever forced against the bootstrap.
{ inputs, lib, config, ... }:
{
  framework.classes.devshell = {
    systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
    outputAttr = "devShells";
    perSystemOutput = true; # devShells.<system>.<name>
    mkInstance = { system, modules, ... }:
      let
        pol = config.framework.lib.pkgsPolicy;
        shellSchema = { lib, ... }: {
          options = {
            packages = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
            };
            shellHook = lib.mkOption {
              type = lib.types.lines;
              default = "";
            };
          };
        };
        evalWith = pkgs: lib.evalModules {
          class = "devshell";
          specialArgs = { inherit pkgs system inputs; };
          modules = modules ++ [ shellSchema pol.optionsModule ];
        };
        policy = (evalWith (pol.bootstrapPkgsFor system)).config.framework.pkgs;
        pkgs = pol.pkgsFor system policy;
        eval = evalWith pkgs;
      in
      pkgs.mkShell {
        packages = eval.config.packages;
        shellHook = eval.config.shellHook;
      };
  };
}
