# Production layout

Everything can live in one flake (see
[getting-started.md](getting-started.md)), but the framework is designed for a
three-repository shape:

Use the `catalog` and `resources` templates for the basic repo skeletons; see
[templates.md](templates.md) for per-file component, profile, and instance
templates.

| Repository | Owns | Visibility |
| --- | --- | --- |
| `flake-charts` (this one) | The framework | public |
| your catalog | `components/`, `profiles/` — reusable, no real identities | usually private |
| your resources | `flake.instances.*` — hosts, homes, users, dev shells | private |

## The catalog flake

A catalog stays minimal: wiring plus two directories.
[import-tree](https://github.com/vic/import-tree) discovers every module file,
so adding a component is adding a file.

```nix
{
  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    flake-parts.follows = "flake-charts/flake-parts";
    import-tree.follows = "flake-charts/import-tree";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
        (inputs.import-tree ./components)
        (inputs.import-tree ./profiles)
      ];
    };
}
```

A catalog is inert: it exports `components` and `profiles` and produces no
configurations, no shells, and no report. Concrete identities — real people,
org-specific accounts, one-off daemons — never live in a catalog; they are
instance data.

## The resources flake

Resources consume the default `catalog` input and declare instances. This flake
owns the runtime pins: class builders run against *its* `nixpkgs`,
`nix-darwin`, and `home-manager` inputs, so upgrading the fleet is bumping locks
here.

```nix
{
  inputs = {
    flake-charts.url = "github:gypradhan/flake-charts";
    catalog.url = "git+ssh://git@github.com/you/your-catalog";

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-parts.follows = "flake-charts/flake-parts";
    import-tree.follows = "flake-charts/import-tree";

    nix-darwin.url = "github:LnL7/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-charts.flakeModules.core
        (inputs.import-tree ./hosts)
        (inputs.import-tree ./homes)
        (inputs.import-tree ./users)
        (inputs.import-tree ./dev-shells)
      ];
    };
}
```

When the input is named `catalog`, `core` automatically adopts
`inputs.catalog.components` and `inputs.catalog.profiles` as this flake's local
catalogs. Inline single-flake projects remain supported: if there is no
`catalog` input, `core` leaves component and profile definitions alone.

Add concrete resources in the resources repository when they are real
deployment targets. CI/CD should build or evaluate those resources directly
rather than relying on generated framework checks.

## Deployment model

One rule decides where configuration goes:

- **System state** — accounts, groups, ssh keys, daemons, machine-wide
  packages — lives in host profiles and user fragments, and deploys with
  `nixos-rebuild switch --flake .#<host>` or
  `darwin-rebuild switch --flake .#<host>`. Accounts exist from first boot.
- **Personal environment** — dotfiles, per-user packages, shell config — lives
  in standalone homes and deploys with
  `home-manager switch --flake .#<home>`, no root required.

Service accounts get no homes; everything a daemon needs is system state.

There is deliberately no link between a user instance and a home instance in
either direction. The convention joining them is the name: a home instance
named `alice` is alice's home. A CI/CD pipeline can join
`homeConfigurations` names against
`frameworkReport.aggregates.user.<targetClass>` and run
`home-manager switch` for each home wherever its user appears.

## Out of scope

Layerable on top without framework changes, deliberately not built in:

- **Secrets.** `user.hashedPasswordFile` is a forward-compatible *reference*
  (a path on the target host); provisioning it is a job for sops-nix or
  similar.
- **Uid allocation.** Pin uids in instance values; the framework will not
  invent them.
- **Deployment tooling.** Outputs are ordinary flake outputs; use
  nixos-rebuild, darwin-rebuild, home-manager, deploy-rs, colmena, or CI as
  you prefer.
