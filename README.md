# flake-charts

[![CI](https://github.com/gypradhan/flake-charts/actions/workflows/ci.yml/badge.svg)](https://github.com/gypradhan/flake-charts/actions/workflows/ci.yml)

A [flake-parts](https://flake.parts) framework for building fleets of flake
outputs — NixOS hosts, nix-darwin hosts, Home Manager homes, dev shells, and
OS users — from a reusable catalog.

flake-charts separates *what things are made of* from *what actually exists*.
You author reusable **components** and **profiles** once (optionally in a
shared catalog flake), then declare **instances**: concrete hosts, homes,
shells, and users that the framework turns into ordinary flake outputs.

## Highlights

- One authoring surface: `flake.components.*`, `flake.profiles.*`,
  `flake.instances.*`
- Built-in classes for `nixos`, `darwin`, `home`, and `devshell` outputs, plus
  a `user` aggregate class that lands OS accounts on matching hosts
- Role-based user-to-host matching with both-sides-must-agree semantics, and a
  queryable placement report (`nix eval .#frameworkReport`)
- Three-tier configuration — component defaults, profile policy, instance
  overrides — enforced by module-system priorities; equal-priority conflicts
  fail loudly instead of merging silently
- Profile-owned package policy (nixpkgs config and overlays) delivered to
  every class, including classes that import nixpkgs themselves
- An extensible class registry: adding a new output type is one small file
- Fail-loud validation: unknown profiles, zero systems, output-key collisions,
  and mistargeted instances are hard errors with actionable messages

## Quick start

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

      # A component: one concern, importable by profiles.
      flake.components.devshell.git = { pkgs, ... }: {
        packages = [ pkgs.git ];
      };

      # A profile: an instantiable bundle of components plus policy.
      flake.profiles.devshell.example = { config, ... }: {
        imports = [ config.flake.components.devshell.git ];
      };

      # An instance: a concrete resource built from a profile.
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

Instances never import components directly: they name profiles, and the
resolver only looks in `flake.profiles.<class>`. Naming a component in an
instance fails as an unknown profile. See
[docs/concepts.md](docs/concepts.md) for why that boundary exists.

## Using a catalog

When reusable components and profiles live in a separate input named `catalog`,
`core` automatically adopts `inputs.catalog.components` and
`inputs.catalog.profiles` as this flake's local catalogs:

```nix
imports = [
  inputs.flake-charts.flakeModules.core
];
```

If no `catalog` input exists, `core` does nothing and inline flakes can keep
declaring `flake.components` and `flake.profiles` directly. The explicit
`defaultCatalogConsumer` module remains available when you want importing that
module to require a `catalog` input.

## Flake modules

| Module | Purpose |
| --- | --- |
| `flakeModules.core` | The schema, class registry, profile resolver, output fan-out, aggregation engine, package-policy machinery, and optional auto-adoption of `inputs.catalog`. |
| `flakeModules.defaultCatalogConsumer` | Strict compatibility module that requires and adopts `inputs.catalog.components` and `inputs.catalog.profiles`. |

## Templates

flake-charts exposes full-flake and per-file templates for every built-in
component namespace, profile namespace, and instance class:

| Template group | Templates |
| --- | --- |
| Full flakes | `catalog`, `resources`, `standalone-devshell` |
| Components | `component-devshell`, `component-nixos`, `component-darwin`, `component-homeManager`, `component-user` |
| Profiles | `profile-devshell`, `profile-nixos`, `profile-darwin`, `profile-homeManager`, `profile-user` |
| Instances | `instance-devshell`, `instance-nixos`, `instance-darwin`, `instance-home`, `instance-user` |

```console
nix flake init -t github:gypradhan/flake-charts#catalog
nix flake init -t github:gypradhan/flake-charts#component-devshell
nix flake init -t github:gypradhan/flake-charts#instance-devshell
```

See [docs/templates.md](docs/templates.md) for the full workflow.

## Built-in classes

| Class | Kind | Produces |
| --- | --- | --- |
| `nixos` | output | `nixosConfigurations.<name>` |
| `darwin` | output | `darwinConfigurations.<name>` |
| `home` | output | `homeConfigurations.<name>` |
| `devshell` | output | `devShells.<system>.<name>` |
| `user` | aggregate | account fragments inside matching `nixos`/`darwin` hosts |

## Documentation

| Doc | Contents |
| --- | --- |
| [Getting started](docs/getting-started.md) | First flake, the three-tier values model in practice |
| [Concepts](docs/concepts.md) | Components, profiles, instances, classes, precedence rules |
| [Classes](docs/classes.md) | Built-in classes, output naming, writing your own class |
| [Aggregates](docs/aggregates.md) | The user class, roles, targeting, the placement report |
| [Package policy](docs/package-policy.md) | Profile-owned nixpkgs config and overlays |
| [Production layout](docs/production.md) | Catalog/resources repository split, deployment model |
| [Templates](docs/templates.md) | Full-flake and per-file starter templates |

## Development

```console
$ nix flake check
```

This runs the framework's test suite: a positive suite asserting the verified
happy path end to end, and a negative suite asserting that every documented
hard error stays a hard error. Both evaluate fixture catalogs and resources
under `tests/fixtures/`.

## License

[MIT](LICENSE)
