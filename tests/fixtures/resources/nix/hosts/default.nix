# Instance file: host-style resources (nixos / darwin). Hosts carry `roles`, identity labels that user instances target. A host may additionally gate who lands on it via accepts.user (intersection semantics: both sides must agree).
{ ... }:
{
  # Single system -> bare output name: nixosConfigurations.example1
  flake.instances.nixos.example1 = {
    profiles = "example";
    systems = [ "x86_64-linux" ];
    roles = [ "server" ];
    values.settings.git.userName = "gagan-nixos"; # tier 3
  };

  # Multiple systems -> fan-out as "<name>@<system>":
  # nixosConfigurations."web@x86_64-linux" and nixosConfigurations."web@aarch64-linux".
  # Users target the instance name "web" (or its roles), never the output keys.
  flake.instances.nixos.web = {
    profiles = "example";
    systems = [ "x86_64-linux" "aarch64-linux" ];
    roles = [ "web" "server" ];
    values.settings.git.userName = "gagan-web";
  };

  flake.instances.darwin.laptop = {
    profiles = "example";
    systems = [ "aarch64-darwin" ];
    roles = [ "workstation" ];
    # Host-side gate: even among users targeting "workstation", only those whose
    # own identity roles include "staff" land here.
    accepts.user.roles = [ "staff" ];
    values.settings.git.userName = "gagan-darwin";
  };
}
