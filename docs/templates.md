# Templates

flake-charts ships basic templates for every framework-owned layer:

- complete catalog, resources, and standalone devshell flakes;
- catalog components for every built-in component namespace;
- catalog profiles for every built-in profile namespace;
- resources instances for every built-in instance class.

Templates use literal placeholders such as `"<component-name>"`,
`"<profile-name>"`, and `"<instance-name>"`. They are quoted so the generated
files are valid Nix before you edit them.

## Full flakes

Create a reusable catalog:

```console
nix flake init -t github:gypradhan/flake-charts#catalog
```

Create a resources flake that consumes a default `catalog` input:

```console
nix flake init -t github:gypradhan/flake-charts#resources
```

Create a minimal standalone catalog-backed devshell:

```console
nix flake init -t github:gypradhan/flake-charts#standalone-devshell
```

## Catalog files

Run per-file templates from the directory where `default.nix` should be
created:

```console
mkdir -p components/devshell/my-tooling
cd components/devshell/my-tooling
nix flake init -t github:gypradhan/flake-charts#component-devshell

mkdir -p profiles/devshell/node
cd profiles/devshell/node
nix flake init -t github:gypradhan/flake-charts#profile-devshell
```

Component templates:

| Template | Writes |
| --- | --- |
| `component-devshell` | `flake.components.devshell."<component-name>"` |
| `component-nixos` | `flake.components.nixos."<component-name>"` |
| `component-darwin` | `flake.components.darwin."<component-name>"` |
| `component-homeManager` | `flake.components.homeManager."<component-name>"` |
| `component-user` | `flake.components.user."<component-name>"` |

Profile templates:

| Template | Writes |
| --- | --- |
| `profile-devshell` | `flake.profiles.devshell."<profile-name>"` |
| `profile-nixos` | `flake.profiles.nixos."<profile-name>"` |
| `profile-darwin` | `flake.profiles.darwin."<profile-name>"` |
| `profile-homeManager` | `flake.profiles.homeManager."<profile-name>"` |
| `profile-user` | `flake.profiles.user."<profile-name>"` |

## Resources files

Run instance templates from the directory where `default.nix` should be
created:

```console
mkdir -p dev-shells/node
cd dev-shells/node
nix flake init -t github:gypradhan/flake-charts#instance-devshell

mkdir -p users/alice
cd users/alice
nix flake init -t github:gypradhan/flake-charts#instance-user
```

Instance templates:

| Template | Writes |
| --- | --- |
| `instance-devshell` | `flake.instances.devshell."<instance-name>"` |
| `instance-nixos` | `flake.instances.nixos."<instance-name>"` |
| `instance-darwin` | `flake.instances.darwin."<instance-name>"` |
| `instance-home` | `flake.instances.home."<instance-name>"` |
| `instance-user` | `flake.instances.user."<instance-name>"` |

`homeManager` is the catalog namespace for Home Manager modules. `home` is the
resources instance class that produces `homeConfigurations`.
