# Package policy

Profiles may declare nixpkgs policy; the framework delivers it to every class:

```nix
flake.profiles.devshell.example = { lib, pkgs, ... }: {
  framework.pkgs.config.allowUnfree = lib.mkDefault true;
  framework.pkgs.overlays = [
    (final: prev: { my-tool = prev.callPackage ./pkgs/my-tool { }; })
  ];
  packages = [ pkgs.my-tool ];   # the same profile can consume its own policy
};
```

## Who sets what

- **Profiles own policy.** `framework.pkgs.config` (an attrset merged into the
  nixpkgs `config`, e.g. `allowUnfree`) and `framework.pkgs.overlays` (a list
  of overlays).
- **Components only consume `pkgs`.** They never set policy — if a component
  set policy, every profile importing it would inherit that decision
  invisibly. The test suite lints the shipped fixture components for this.
- **Instances opt in by choosing profiles.** There is no consumer-global
  package-policy file, and none is needed.

Merge semantics are the module system's own: overlays concatenate, config
attrsets merge, and equal-priority scalar conflicts throw. Broad or base
profiles should therefore set policy with `lib.mkDefault`; a plain assignment
is the deliberate "this profile insists" form.

## How it is delivered

Two mechanisms, chosen per class:

- **nixos / darwin** build `pkgs` through their own module systems, so the
  framework appends a bridge module that lowers `framework.pkgs.*` into the
  platform's normal `nixpkgs.config` / `nixpkgs.overlays` options. It never
  sets `nixpkgs.pkgs`, so `nixpkgs.hostPlatform` and per-host nixpkgs settings
  keep working.
- **devshell / home** import nixpkgs *before* any module can speak, so those
  classes run a two-pass evaluation: pass 1 evaluates the instance's modules
  against a shared bootstrap `pkgs` and forces only `config.framework.pkgs`
  (cheap — laziness means no package list is ever forced against the
  bootstrap); pass 2 re-evaluates with the policy-applied `pkgs`.

## The two-pass contract

Policy must not close over the module argument `pkgs`, because pass 1 supplies
the bootstrap package set:

- `framework.pkgs.config` is plain data (`allowUnfree = true`, not something
  computed from `pkgs`);
- overlays derive packages from their own `final`/`prev` arguments, which is
  what overlays should do anyway.

## Verifying policy end to end

A cheap way to prove your policy reaches the final package set is a marker
overlay — tracer dye in the water system:

```nix
framework.pkgs.overlays = [
  (final: prev: { policy-marker = prev.writeText "policy-marker" "ok"; })
];
```

Then consume `pkgs.policy-marker` from the same profile and assert on it in a
flake check. The framework's own test suite does exactly this across all four
built-in output classes (see `tests/checks.nix`).
