{ pkgs, ... }: {
  imports = [ ./yubikey.nix ];
  environment.systemPackages = with pkgs; [
    opensc
    gnupg
    pcsclite
  ];

  hardware.gpgSmartcards.enable = true;

  services = {
    udev.packages = with pkgs; [ yubikey-personalization ];
    pcscd.enable = true;
  };

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = false;
    pinentryPackage = pkgs.pinentry-curses;
  };

}
