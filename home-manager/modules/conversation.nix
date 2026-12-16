{ pkgs, inputs, ... }:

{
  programs = {
    vesktop = {
      enable = true;

      vencord.settings = {
        autoUpdate = true;
        autoUpdateNotification = true;
        notifyAboutUpdates = true;

        plugins = {
          ClearURLs.enabled = true;
          FixYoutubeEmbeds.enabled = true;
        };
      };
    };
  };
  home.packages = with pkgs; [
    inputs.sable.packages.${pkgs.stdenv.hostPlatform.system}.sable-desktop
    telegram-desktop
    signal-desktop
  ];
}
