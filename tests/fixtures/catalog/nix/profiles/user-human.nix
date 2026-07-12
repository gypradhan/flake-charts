# A user profile: a reusable bundle/policy, ready to instantiate. A human
# is a normal login account. Nothing more: no wheel, no docker, no
# networkmanager unless a downstream profile or the instance says so.
#
# Profiles own account lowering (base is options-only): human accounts exist
# on both platforms, so this profile emits both fragments.
{ config, ... }:
let
  userComponents = config.flake.components.user;
in
{
  flake.profiles.user.human = { userName, config, lib, ... }: {
    imports = [ userComponents.base ];

    nixos.users.users.${userName} = {
      isNormalUser = true;
      extraGroups = config.user.groups;
      openssh.authorizedKeys.keys = config.user.sshAuthorizedKeys;
    } // lib.optionalAttrs (config.user.uid != null) { uid = config.user.uid; }
    // lib.optionalAttrs (config.user.hashedPasswordFile != null) {
      hashedPasswordFile = config.user.hashedPasswordFile;
    };

    # nix-darwin only manages accounts listed in users.knownUsers, and managing
    # requires an explicit uid — no uid, no darwin account, loudly. The
    # throw sits on the whole fragment, so it fires the moment a darwin host
    # consumes this user; nixos-only users without a uid never force it.
    darwin =
      if config.user.uid == null then
        throw "catalog: darwin user '${userName}' requires user.uid — nix-darwin manages accounts via users.knownUsers, which needs an explicit uid"
      else {
        users.knownUsers = [ userName ];
        users.users.${userName} = {
          home = "/Users/${userName}";
          uid = config.user.uid;
          openssh.authorizedKeys.keys = config.user.sshAuthorizedKeys;
        };
      };
  };
}
