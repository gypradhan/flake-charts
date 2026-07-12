# A single-class component: the minimum a nix-darwin config needs to evaluate.
{ ... }:
{
  flake.components.darwin.darwin-base = { ... }: {
    system.stateVersion = 6;
  };
}
