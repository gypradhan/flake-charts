# A user profile: a system account. Gets its own primary group and nothing
# else: no wheel, no docker. Service accounts also get no homes: everything
# a daemon needs is system state — put the unit itself in the instance's values
# (see the backup-agent fixture for the pattern) or in a reusable profile once
# the behavior is productized.
#
# NixOS-only for now: this profile deliberately defines no darwin fragment, so
# a service user matching a darwin host hits the engine's missing-fragment
# hard error — darwin service-account semantics are not invented yet.
{ config, ... }:
let
  userComponents = config.flake.components.user;
in
{
  flake.profiles.user.service = { userName, config, lib, ... }: {
    imports = [ userComponents.base ];
    nixos.users.users.${userName} = {
      isSystemUser = true;
      group = lib.mkDefault userName; # NixOS requires a primary group for system users
      extraGroups = config.user.groups;
      openssh.authorizedKeys.keys = config.user.sshAuthorizedKeys;
    } // lib.optionalAttrs (config.user.uid != null) { uid = config.user.uid; };
    nixos.users.groups.${userName} = { };
  };
}
