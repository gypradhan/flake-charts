# Instance file: standalone homes (the only kind; homes never ride inside
# host builds). The class is "home" (the resource), backed by Home Manager (the
# library). The username defaults from the instance name — a home
# instance named "alice" is alice's home; that convention is also the CI/CD
# join key against frameworkReport.aggregates.user.
#
# Output naming: the output key is deployment identity, the username is user
# identity. A single-system home keeps the bare key; a multi-system home fans
# out as "<name>@<system>" — but home.username never contains @system.
{ ... }:
{
  # Single system -> bare output key: homeConfigurations.alice.
  # Deploy with:  home-manager switch --flake .#alice
  flake.instances.home.alice = {
    profiles = "example";
    systems = [ "x86_64-linux" ];
    values.settings.git.userName = "alice-home"; # tier 3
  };

  # Demo/check only: this intentionally creates another deployable home for the
  # same logical user as `alice`, so the positive checks can prove multi-system
  # @ naming without changing the real single-system alice example. Do not
  # deploy both `alice` and `alice-multi@x86_64-linux` to the same machine.
  #
  # Multiple systems -> homeConfigurations."alice-multi@x86_64-linux" and
  # homeConfigurations."alice-multi@aarch64-darwin". The logical user is still
  # alice: home.username is a plain tier-3 assignment (100), beating the
  # instance-name mkDefault (1000).
  # Demo deploy command:  home-manager switch --flake '.#alice-multi@aarch64-darwin'
  flake.instances.home.alice-multi = {
    profiles = "example";
    systems = [ "x86_64-linux" "aarch64-darwin" ];
    values = {
      home.username = "alice";
      settings.git.userName = "alice-home";
    };
  };
}
