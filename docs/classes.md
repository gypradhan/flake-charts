# Classes

A class registration is one entry in `framework.classes.<name>`. The built-in
classes each live in one file under `modules/classes/`, auto-discovered by
`modules/export.nix` — your own classes follow the same pattern in your flake.

## Registry fields

| Field | Applies to | Meaning |
| --- | --- | --- |
| `systems` | output | Default systems instances fan out over when they don't set their own. |
| `outputAttr` | output | Flake output the class writes, e.g. `"nixosConfigurations"`. |
| `perSystemOutput` | output | `true` nests results as `<outputAttr>.<system>.<name>` (devShells style); `false` is host-style. |
| `mkInstance` | output | Builder, called as `{ name, system, modules }: <flake output value>`. |
| `aggregateInto` | aggregate | Output-class names this class contributes into. Non-empty makes the class an aggregate class. |
| `mkContribution` | aggregate | Builder, called once per (instance × target class) as `{ name, targetClass, modules, values }: [ module ]`. |
| `moduleNamespace` | both | The `flake.profiles.<namespace>` this class resolves profile names against; defaults to the class name. |

An output class must set `outputAttr` and `mkInstance`; an aggregate class
must set `mkContribution`. A class missing its kind's fields is a hard error
at registration, not a null-call later.

## Built-in output classes

| Class | Default systems | Output | Notes |
| --- | --- | --- | --- |
| `nixos` | `x86_64-linux`, `aarch64-linux` | `nixosConfigurations.<key>` | `nixpkgs.hostPlatform` set from the instance's system. |
| `darwin` | `aarch64-darwin`, `x86_64-darwin` | `darwinConfigurations.<key>` | Declares the `flake.darwinConfigurations` option itself. |
| `home` | `x86_64-linux`, `aarch64-darwin` | `homeConfigurations.<key>` | See identity convention below. |
| `devshell` | all four | `devShells.<system>.<name>` | Brings its own tiny schema: `packages`, `shellHook`. |

All four deliver profile-owned package policy — see
[package-policy.md](package-policy.md).

### The home class

- Homes are standalone: activate with `home-manager switch --flake .#<name>`.
  They never ride inside a host build. Hosts own accounts (see
  [aggregates.md](aggregates.md)); homes own the personal environment.
- `moduleNamespace = "homeManager"`: home profiles live under
  `flake.profiles.homeManager.*` because Home Manager's own evaluation
  requires modules tagged with class `homeManager`, and that check is worth
  keeping. The *instance* class is still `home`
  (`flake.instances.home.<name>`).
- Identity convention: the instance name is the username. The class injects
  `home.username = mkDefault <name>` and a platform-appropriate
  `home.homeDirectory`; override either in one line of instance `values` when
  the local login differs.
- Declare `systems` explicitly on each home instance, and prefer exactly one:
  a single-system home keeps the bare output key (`.#alice`), which is what
  the `home-manager switch` workflow expects. Multiple systems fan out as
  `alice@x86_64-linux`-style keys.

## Output naming

The instance name is the *logical* identity; the system is a deployment
target. The generated key is:

- `perSystemOutput = true` → `<outputAttr>.<system>.<name>` — the flake schema
  already keys these outputs by system;
- host-style, one system → `<outputAttr>.<name>`;
- host-style, several systems → `<outputAttr>."<name>@<system>"` per system.

Two instances (or fan-out keys) claiming the same output path is a hard error.
So is an instance whose `systems` resolves to the empty list — an instance may
not silently vanish. Aggregate targeting always uses instance names, never
generated output keys: a multi-system host is still one name.

## Writing your own class

There is no upstream module system for dev shells, so the built-in `devshell`
class brings its own schema and evaluates instance modules with
`lib.evalModules`. It is the template for any new output type:

```nix
{ inputs, lib, config, ... }:
{
  framework.classes.devshell = {
    systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
    outputAttr = "devShells";
    perSystemOutput = true;
    mkInstance = { system, modules, ... }:
      let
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
        eval = lib.evalModules {
          class = "devshell";
          specialArgs = { inherit system inputs; pkgs = import inputs.nixpkgs { inherit system; }; };
          modules = modules ++ [ shellSchema ];
        };
      in
      (import inputs.nixpkgs { inherit system; }).mkShell {
        packages = eval.config.packages;
        shellHook = eval.config.shellHook;
      };
  };
}
```

(The shipped class additionally routes `pkgs` through the package-policy
machinery instead of importing nixpkgs directly — read
`modules/classes/devshell.nix` for the full version.)

Two practical notes:

- If flake-parts does not declare an option for your `outputAttr`, declare it
  yourself in the class file, or two instances will produce un-mergeable
  definitions. The `darwin` class shows the pattern:

  ```nix
  options.flake.darwinConfigurations = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
  };
  ```

- Builders receive a finished module list. Profile resolution, validation, and
  aggregation have already happened; `mkInstance` should only assemble the
  backend evaluation.
