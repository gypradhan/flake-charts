{ ... }:
{
  flake.instances.user."<instance-name>" = {
    profiles = [ "<profile-name>" ];
    roles = [ "<role>" ];
    targets.roles = [ "<target-role>" ];
    values = { };
  };
}
