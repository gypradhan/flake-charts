# Negative-test fixture: a profile that consumes an unfree package but sets NO
# framework.pkgs.config.allowUnfree policy. Forcing an instance of it must throw
# nixpkgs' unfree refusal — proving the package-policy gate actually gates.
# Package policy is profile-owned (components may not set framework.pkgs), so the
# unfree marker and the deliberately-absent policy both live here.
{ lib, config, ... }:
let
  unfreeOverlay = final: prev: {
    unfree-marker = prev.hello.overrideAttrs (o: {
      meta = (o.meta or { }) // { license = lib.licenses.unfree; };
    });
  };
in
{
  flake.profiles.devshell.unfree-bad = { pkgs, ... }: {
    imports = [ config.flake.components.devshell.node ];
    framework.pkgs.overlays = [ unfreeOverlay ];
    # Deliberately no framework.pkgs.config.allowUnfree.
    packages = [ pkgs.unfree-marker ];
  };
}
