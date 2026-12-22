{
  pkgs,
  inputs,
  ...
}:
{
  home.packages = [
    # pkgs.spotify
    pkgs.strawberry
    inputs.puppy-toetaps.packages.${pkgs.stdenv.hostPlatform.system}.default

    pkgs.feishin
  ];
}
