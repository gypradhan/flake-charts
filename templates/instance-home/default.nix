{ ... }:
{
  flake.instances.home."<instance-name>" = {
    profiles = "<profile-name>";
    systems = [ "x86_64-linux" ];
    values.home.stateVersion = "<state-version>";
  };
}
