{ ... }:
{
  flake.instances.darwin."<instance-name>" = {
    profiles = "<profile-name>";
    systems = [ "aarch64-darwin" ];
    roles = [ "<role>" ];
    values = { };
  };
}
