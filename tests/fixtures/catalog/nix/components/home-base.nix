# A single-class component: the minimum a home-manager config needs to evaluate.
# Identity-agnostic: home.username / home.homeDirectory arrive from the
# `home` class's injection (instance name convention) or instance values, never
# hardcoded here, so one home module can serve any person on any machine. (The
# module lives under flake.components.homeManager.* — that is the module namespace
# home-manager's _class check requires; the public resource class is `home`.)
{ ... }:
{
  flake.components.homeManager.home-base = { ... }: {
    home.stateVersion = "25.05";
  };
}
