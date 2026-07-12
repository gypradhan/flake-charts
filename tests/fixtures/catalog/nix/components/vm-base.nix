# A single-class component: the minimum for a NixOS config to evaluate to a
# toplevel derivation. `boot.isContainer` skips bootloader/filesystem assertions,
# keeping the fixture cheap to evaluate.
{ ... }:
{
  flake.components.nixos.vm-base = { ... }: {
    boot.isContainer = true;
    system.stateVersion = "25.05";
  };
}
