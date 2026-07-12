# A user profile: a human with admin policy. Tier 2: `mkDefault`, so an
# instance's plain `values.user.groups = [...]` (priority 100) beats it.
# Instantiate a real admin as:
#   flake.instances.user.<login> = { profiles = [ "admin" ]; ... };
{ config, ... }:
let
  catalogUser = config.flake.profiles.user;
in
{
  flake.profiles.user.admin = { lib, ... }: {
    imports = [ catalogUser.human ];
    user.groups = lib.mkDefault [ "wheel" ]; # tier 2 policy
  };
}
