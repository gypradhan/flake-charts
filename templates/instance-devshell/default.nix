{ ... }:
{
  flake.instances.devshell."<instance-name>" = {
    profiles = "<profile-name>";
    systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    values = { };
  };
}
