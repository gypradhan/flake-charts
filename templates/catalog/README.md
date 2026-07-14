# flake-charts catalog

This flake owns reusable `components/` and `profiles/`. It should not contain
real hosts, homes, users, or other concrete deployment instances.

Add catalog modules with per-type templates:

```console
mkdir -p components/devshell/<component-name>
cd components/devshell/<component-name>
nix flake init -t github:gypradhan/flake-charts#component-devshell

mkdir -p profiles/devshell/<profile-name>
cd profiles/devshell/<profile-name>
nix flake init -t github:gypradhan/flake-charts#profile-devshell
```

Replace placeholder names such as `"<component-name>"` and
`"<profile-name>"` after initializing each file template.
