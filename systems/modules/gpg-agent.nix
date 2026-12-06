{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    yubikey-personalization
    yubikey-manager
    yubioath-flutter
    yubikey-agent
    libfido2
    opensc
    gnupg
    pcsclite
  ];

  hardware.gpgSmartcards.enable = true;

  services = {
    udev.packages = with pkgs; [ yubikey-personalization ];
    pcscd.enable = true;
    yubikey-agent.enable = true;

  };

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = false;
    pinentryPackage = pkgs.pinentry-curses;
  };

}
