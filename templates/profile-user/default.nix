{ ... }:
{
  flake.profiles.user."<profile-name>" = { userName, ... }: {
    nixos.users.users.${userName} = {
      isNormalUser = true;
    };

    darwin.users.users.${userName} = {
      home = "/Users/${userName}";
    };
  };
}
