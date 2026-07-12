# Concepts

## The three authoring surfaces

Everything you write for flake-charts lands in one of three option trees:

| Surface | What it holds | Who consumes it |
| --- | --- | --- |
| `flake.components.<class>.<name>` | Single-concern building blocks | Profiles (via `imports`) |
| `flake.profiles.<class>.<name>` | Instantiable bundles: components + policy | Instances (by name) |
| `flake.instances.<class>.<name>` | Concrete resources | The framework engine |

The intuition: a component is a part, a profile is a finished kit. You want
consumers instantiating `example`, `admin`, or `human` — not `git` or
`vm-base`, which are implementation pieces that only make sense composed.

## The structural boundary

Instances reference profiles by name:

```nix
flake.instances.devshell.dev = {
  profiles = "example";        # a string or a list of strings
};
```

The resolver reads names out of `config.flake.profiles.<class>` and nowhere
else. A component name used as an instance profile fails as an unknown
profile, with the catalog's actual profile names in the error message. This is
an API boundary, not a sandbox: authors can still write arbitrary Nix, but the
framework does not offer component instantiation as a supported path, so the
public contract of a catalog is exactly its profile set.

Profiles import components by option path:

```nix
flake.profiles.devshell.example = { config, ... }: {
  imports = [ config.flake.components.devshell.git ];
};
```

## Classes

A **class** is a kind of resource. Each class is registered in
`framework.classes.<name>` and is one of:

- an **output class** — its instances become flake outputs
  (`nixos`, `darwin`, `home`, `devshell` are built in);
- an **aggregate class** — its instances produce no outputs of their own and
  instead contribute module fragments into matching instances of other
  classes (`user` is built in; it lands account fragments on hosts).

Adding a class is one file that writes one `framework.classes.<name>` entry —
see [classes.md](classes.md).

## Class tagging

Components and profiles are wrapped with the module system's `_class` tag,
matching their class name. Backends that check the tag keep their safety
guarantees — Home Manager, for example, refuses modules whose class is not
`homeManager`, which prevents a home module from being imported into a NixOS
host by accident. Where the public class name and the required tag differ, the
class maps between them (the `home` class reads profiles from
`flake.profiles.homeManager`).

Modules under the `generic` namespace are left untagged so they can be
imported into any class.

## The value model

Three tiers, implemented purely with module-system priorities:

| Tier | Written as | Priority |
| --- | --- | --- |
| 1 — component default | `default = ...` in an option | 1500 |
| 2 — profile policy | `lib.mkDefault ...` | 1000 |
| 3 — instance override | plain assignment in `values` | 100 |
| escape hatch | `lib.mkForce ...` | 50 |

Lower priority number wins. Position in the module list never decides
precedence; only priorities do.

Two consequences worth internalizing:

- **Conflicts throw.** Two equal-priority plain assignments to the same scalar
  option are an evaluation error, not a merge. That forces every setting to
  its rightful owner instead of letting import order pick a winner silently.
- **Ownership is a convention the errors enforce.** For example, host values
  are not the override surface for user-owned configuration: if a host and a
  user both plain-assign the same option, evaluation fails, and the fix is to
  move the setting where it belongs (host policy in host values, user policy
  in user values or profiles).

Instance `values` is a full deferred module, so it can also be a module
*function* — useful when a concrete one-off (say, a daemon riding with a
service account) needs module arguments. One-off behavior stays instance-side;
promote it to a profile only when it becomes reusable.
