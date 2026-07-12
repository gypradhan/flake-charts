# Instance file: users. Concrete identities live here, not in the catalog — a
# public reusable catalog ships no real people or org-specific accounts. An
# instance names a reusable catalog profile, its own identity roles, where it
# wants to land, and its identity data as tier-3 `values`. The instance name is
# the login name. Users produce no flake outputs — they land inside
# matching hosts; inspect with:  nix eval .#frameworkReport.aggregates.user
{ ... }:
{
  flake.instances.user.alice = {
    profiles = [ "admin" ];                      # reusable catalog profile
    roles = [ "staff" ];                        # identity — matched by hosts' accepts.user.roles
    targets.roles = [ "server" "workstation" ]; # destination — matched against hosts' roles
    # Identity data belongs to the instance. `groups` is a plain assignment
    # (priority 100) so it beats admin's `user.groups = mkDefault [ "wheel" ]`.
    values.user = {
      sshAuthorizedKeys = [ "ssh-ed25519 AAAAC3NzaREPLACEMEwithyourrealkey alice@example.com" ];
      uid = 1000;                               # pinned: alice lands on multiple hosts
      groups = [ "wheel" "video" ];             # tier 3
      # Forward-compatible secret-file reference (a path on the target host) —
      # no secret material in config, no provider wired up yet. Lowered into
      # users.users.alice.hashedPasswordFile on NixOS only.
      hashedPasswordFile = "/run/secrets/alice-password";
    };
  };

  flake.instances.user.backup-agent = {
    profiles = [ "service" ];                    # reusable catalog profile
    targets.roles = [ "server" ];
    # `values` is a deferredModule, so it can be a full module function taking
    # the per-user eval's args — the concrete daemon rides with the concrete
    # account, while the catalog stays free of one-off workloads ("no schema
    # ceiling", now instance-side).
    values = { userName, ... }: {
      nixos.systemd.services.backup-probe = {
        description = "backup probe";
        serviceConfig = {
          Type = "oneshot";
          User = userName;
        };
        script = "true";
      };
    };
  };
}
