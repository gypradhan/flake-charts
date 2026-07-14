{ ... }:
{
  flake.components.user."<component-name>" = { lib, ... }: {
    options.user."<component-name>".enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable <component-name> user settings.";
    };
  };
}
