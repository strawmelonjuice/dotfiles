{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    yubikey-personalization
    yubikey-manager
    yubioath-flutter
    yubikey-agent
    libfido2
  ];
  services.yubikey-agent.enable = true;
}
