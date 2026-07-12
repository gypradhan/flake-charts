# Aggregate classes and users

An aggregate class produces no flake outputs. Its instances declare *where
they want to land*, and the framework appends their module fragments to every
matching instance of the target classes. The engine stays domain-agnostic: it
moves opaque module lists and never learns what a "user" is.

The shipped `user` class aggregates into `nixos` and `darwin`: declare a
person or service account once, and its account fragment lands on every
matching host.

## Declaring users

```nix
# The instance name is the login name.
flake.instances.user.alice = {
  profiles = [ "admin" ];                      # reusable catalog profile
  roles = [ "staff" ];                         # alice's identity labels
  targets.roles = [ "server" "workstation" ];  # where she wants to land
  values.user = {
    sshAuthorizedKeys = [ "ssh-ed25519 AAAA... alice@example.com" ];
    uid = 1000;
    groups = [ "wheel" "video" ];
  };
};

flake.instances.user.backup-agent = {
  profiles = [ "service" ];
  targets.roles = [ "server" ];
  # values is a deferred module, so it can be a function of module args —
  # the concrete daemon rides with the concrete account:
  values = { userName, ... }: {
    nixos.systemd.services.backup-probe = {
      serviceConfig = { Type = "oneshot"; User = userName; };
      script = "true";
    };
  };
};
```

Hosts carry roles, and may gate who lands on them:

```nix
flake.instances.nixos.web = {
  profiles = "example";
  systems = [ "x86_64-linux" ];
  roles = [ "web" "server" ];
};

flake.instances.darwin.laptop = {
  profiles = "example";
  systems = [ "aarch64-darwin" ];
  roles = [ "workstation" ];
  accepts.user.roles = [ "staff" ];   # only staff-role users land here
};
```

## Matching semantics

Matching is intersection-based: **both sides must agree**.

- The aggregate instance must *want* the target:
  `targets.allHosts`, or the target's instance name in `targets.hosts`, or a
  non-empty intersection of `targets.roles` with the target's `roles`.
- The target must *accept* the instance:
  `accepts.<class>` empty or omitted (accept everything that targeted me), or
  the instance's name in `accepts.<class>.names`, or a non-empty intersection
  of the instance's `roles` with `accepts.<class>.roles`.

The symmetric rule that makes this easy to remember: **you always match the
other side's `roles`**. A user's `targets.roles` are checked against host
roles; a host's `accepts.user.roles` are checked against user roles.

`targets.hosts` names framework *instances*, never flake output keys — a
multi-system host is one name.

## Hard errors

The framework refuses, with actionable messages, rather than silently
ignoring:

- an aggregate instance with no targets at all (`allHosts` is the explicit
  everywhere-switch);
- `targets.hosts` naming unknown instances (the error lists the known ones);
- `accepts.<class>` for a class that is not an aggregate class, or that does
  not aggregate into this instance's class;
- `accepts.<class>.names` naming unknown instances;
- `targets` on an output-class instance, or `accepts`/`systems` on an
  aggregate instance (the field would be meaningless — probably a typo or a
  wrong mental model);
- aggregation into another aggregate class (no cascading);
- a user matching a host of a platform it defines no fragment for — for
  example, the shipped `service` profile is NixOS-only, so a service user
  matching a darwin host fails loudly instead of being skipped.

## How contributions are built

Each user contribution is one isolated `lib.evalModules` over the user's
profiles plus its instance `values`, with `userName` as a special argument.
The eval exposes per-platform fragment options (`nixos`, `darwin`); only the
pre-baked, name-disambiguated fragment (`users.users.alice...`) reaches the
host evaluation. Consequences:

- multiple users on one host cannot collide by construction;
- instance `values` participates in the *user* eval, so tier-3 overrides beat
  profile `mkDefault`s exactly as everywhere else;
- contributions are memoized per (instance × target class) — evaluation cost
  scales with users × classes, not users × hosts.

The final module list for a host is
`resolved profiles ++ [ instance values ] ++ contributions`, and order does
not decide precedence — priorities do. A host and a user plain-assigning the
same scalar option is a conflict error, which forces the setting to its
rightful owner.

## The placement report

```console
$ nix eval .#frameworkReport.aggregates.user --json
{"darwin":{"laptop":["alice"]},
 "nixos":{"example1":["alice","backup-agent"],"web":["alice","backup-agent"]}}
```

Shape: `aggregates.<aggregateClass>.<targetClass>.<targetInstance> = [ names ]`.
It is class-qualified — `nixos.laptop` and `darwin.laptop` never merge — and
it is computed with the engine's own matching function, so it cannot disagree
with what actually gets built.

## Caveats

- **nix-darwin manages, it does not provision.** Accounts must be listed in
  `users.knownUsers` and need an explicit `uid`. The shipped `human` profile
  wires both and fails loudly when a darwin-matched user has no uid.
- **Pin uids for multi-host users.** Uid stability across a fleet is the
  author's job; set `user.uid` on any user that lands on more than one host.
- **Host roles live on the host instance**, not in profiles — targeting
  resolves before host evaluation.
- **Users are not homes.** The user class contributes accounts and has no Home
  Manager wiring. Personal environments are standalone `home` instances (see
  [classes.md](classes.md#the-home-class) and
  [production.md](production.md#deployment-model)).
