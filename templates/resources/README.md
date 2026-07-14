# flake-charts resources

This flake owns concrete instances: hosts, homes, users, and dev shells. The
input named `catalog` is adopted automatically by `flakeModules.core`; no
manual `flake.components` or `flake.profiles` bridge is needed.

Add resource modules with per-type templates:

```console
mkdir -p dev-shells/<instance-name>
cd dev-shells/<instance-name>
nix flake init -t github:gypradhan/flake-charts#instance-devshell

mkdir -p hosts/<instance-name>
cd hosts/<instance-name>
nix flake init -t github:gypradhan/flake-charts#instance-nixos
```

Replace placeholder names such as `"<instance-name>"` and
`"<profile-name>"` after initializing each file template.
