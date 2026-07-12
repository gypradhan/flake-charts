# Instance file (a "resource"): names resources and instantiates profiles.
# Writes flake.instances.<class>.<name>, never flake.profiles.
{ ... }:
{
  # One dev shell built for every listed system as devShells.<system>.dev.
  flake.instances.devshell.dev = {
    profiles = "example";
    systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
    values.settings.git.userName = "gagan"; # tier 3 override — beats the mkDefault policy
  };
}
