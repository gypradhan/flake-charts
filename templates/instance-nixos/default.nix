{ ... }:
{
  flake.instances.nixos."<instance-name>" = {
    profiles = "<profile-name>";
    systems = [ "x86_64-linux" ];
    roles = [ "<role>" ];
    values = { };
  };
}
