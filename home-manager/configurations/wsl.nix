{ pkgs, ... }: {
  imports = [
    ../modules/basic-user-setup.nix
  ];

  targets.genericLinux.enable = true;
  targets.genericLinux.gpu.enable = true;

  home.sessionVariables = {
    SSH_ASKPASS = "${pkgs.kdePackages.ksshaskpass}/bin/ksshaskpass";
    GIT_ASKPASS = "${pkgs.kdePackages.ksshaskpass}/bin/ksshaskpass";
    EDITOR = "nvim";
    PASSWORD_STORE_TYPE = "basic";
  };

  home.stateVersion = "26.05";
}
