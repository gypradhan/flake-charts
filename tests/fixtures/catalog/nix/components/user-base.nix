# A component: the shared `user.*` option schema, and nothing else. Lowering
# into platform account fragments is owned by the profiles (human/service): if
# a component picked the account shape, every profile importing it would
# inherit human-account semantics by accident (service users would silently get
# the darwin /Users/<name> fragment). This is catalog content, not engine
# code — the engine never sees `user.*` options; it only receives the
# pre-baked nixos/darwin fragments.
#
# The options cover the common 90%. Anything else is written straight into the
# fragments from a profile or an instance's `values` — no schema ceiling.
#
# `userName` is a specialArg of the per-user eval (the instance name is the
# login name); the profiles bake it into every fragment they emit, so
# multiple users on one host merge as distinct users.users.<name> paths.
#
# (File lives flat in components/ — the module name stays `user.base`; file
# paths do not mirror the module namespace.)
{ ... }:
{
  flake.components.user.base = { lib, ... }: {
    options.user = {
      groups = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Supplementary groups (nixos extraGroups). Profiles set policy with mkDefault; instances override plainly.";
      };
      sshAuthorizedKeys = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      uid = lib.mkOption {
        type = lib.types.nullOr lib.types.int;
        default = null;
        description = "Pin for fleet-wide stability; required on darwin — the human profile enforces that.";
      };
      hashedPasswordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Path on the target host to a file containing the user's hashed
          password — a secret reference, never a literal hash in config.
          Forward-compatible surface: lowered on NixOS by the human profile;
          secret provisioning (sops etc.) is out of scope here.
        '';
      };
    };
  };
}
