# A component: one concern (git), exported for many classes from a single file.
# It declares its own value options with defaults — tier 1 of the
# three-tier values model (component default -> profile policy -> instance override).
{ lib, ... }:
let
  # Shared value schema imported by every class variant below. The `default`
  # here is the tier-1 value; it wins only if nobody downstream sets it.
  values = {
    options.settings.git.userName = lib.mkOption {
      type = lib.types.str;
      default = "default-user"; # tier 1
      description = "git user.name that this component's config reads.";
    };
    options.settings.git.userEmail = lib.mkOption {
      type = lib.types.str;
      default = "default@example.com";
    };
  };
in
{
  flake.components.devshell.git = { config, pkgs, ... }: {
    imports = [ values ];
    packages = [ pkgs.git ];
    shellHook = ''
      echo "git  -> ${config.settings.git.userName} <${config.settings.git.userEmail}>"
    '';
  };

  flake.components.nixos.git = { config, pkgs, ... }: {
    imports = [ values ];
    environment.systemPackages = [ pkgs.git ];
    # Prove the merged value reaches real config: readable at
    # config.environment.etc."git-user".text
    environment.etc."git-user".text = config.settings.git.userName;
  };

  flake.components.darwin.git = { config, pkgs, ... }: {
    imports = [ values ];
    environment.systemPackages = [ pkgs.git ];
    environment.etc."git-user".text = config.settings.git.userName;
  };

  flake.components.homeManager.git = { config, ... }: {
    imports = [ values ];
    programs.git = {
      enable = true;
      settings.user.name = config.settings.git.userName;
      settings.user.email = config.settings.git.userEmail;
    };
  };
}
