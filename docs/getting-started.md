# Getting started

## Prerequisites

A flakes-enabled Nix. Everything below works with stock `nix` ≥ 2.19.

## Your first flake

flake-charts is consumed as a flake-parts module. The smallest useful flake
defines one component, one profile, and one instance of the built-in
`devshell` class:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-charts.url = "github:gypradhan/flake-charts";
    flake-parts.follows = "flake-charts/flake-parts";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.flake-charts.flakeModules.core ];

      flake.components.devshell.git = { pkgs, ... }: {
        packages = [ pkgs.git ];
      };

      flake.profiles.devshell.example = { config, ... }: {
        imports = [ config.flake.components.devshell.git ];
      };

      flake.instances.devshell.dev = {
        profiles = "example";
        systems = [ "x86_64-linux" "aarch64-darwin" ];
      };
    };
}
```

```console
$ nix develop .#dev
```

What happened:

1. The **component** `devshell.git` declares one concern: git belongs in the
   shell.
2. The **profile** `devshell.example` bundles components into something meant
   to be instantiated. Profiles import components by option path
   (`config.flake.components.<class>.<name>`), never by file path.
3. The **instance** `devshell.dev` names the profile and picks systems. The
   framework evaluates the module set per system and emits
   `devShells.x86_64-linux.dev` and `devShells.aarch64-darwin.dev`.

Instances can only name profiles. `profiles = "git"` would fail with an
unknown-profile error listing what the catalog actually exports — components
are deliberately not instantiable.

## Using a shared catalog

If components and profiles already live in a separate flake input named
`catalog`, `core` adopts that catalog automatically. The consumer flake only
declares concrete instances:

```nix
{
  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    catalog.url = "git+ssh://git@github.com/you/your-catalog.git?dir=nix";

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-parts.follows = "flake-charts/flake-parts";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
      ];

      flake.instances.devshell.dev = {
        profiles = "example";
        systems = [ "x86_64-linux" "aarch64-darwin" ];
      };
    };
}
```

The default catalog input must be named `catalog`, and that catalog flake must
export `components` and `profiles`. If there is no `catalog` input, `core`
leaves catalog adoption alone so inline flakes can define components and
profiles directly.

## Options and the three value tiers

Components declare their own options; profiles set policy; instances override.
The three tiers are ordinary module-system priorities:

```nix
flake.components.devshell.greeting = { config, lib, ... }: {
  options.settings.greeting = lib.mkOption {
    type = lib.types.str;
    default = "hello";                  # tier 1: component default (1500)
  };
  config.shellHook = ''
    echo "\${config.settings.greeting}"
  '';
};

flake.profiles.devshell.example = { config, lib, ... }: {
  imports = [ config.flake.components.devshell.greeting ];
  settings.greeting = lib.mkDefault "hello, team";   # tier 2: policy (1000)
};

flake.instances.devshell.dev = {
  profiles = "example";
  systems = [ "x86_64-linux" ];
  values.settings.greeting = "hello, just this shell";   # tier 3: plain (100)
};
```

A plain assignment in instance `values` beats a profile's `mkDefault`, which
beats the component default. Two *plain* assignments to the same scalar option
throw a conflict instead of one silently winning — see
[concepts.md](concepts.md#the-value-model) for why that is a feature.

## Inspecting what the framework built

```console
$ nix flake show                # generated outputs, per class
$ nix eval .#frameworkReport    # aggregate placement report (once you use users)
```

## Next steps

- [Concepts](concepts.md) — the model behind the three surfaces
- [Templates](templates.md) — full-flake and per-file starters
- [Classes](classes.md) — nixos/darwin/home shells and hosts, and your own classes
- [Aggregates](aggregates.md) — declare a user once, land it on matching hosts
- [Production layout](production.md) — splitting catalog and resources into repos
