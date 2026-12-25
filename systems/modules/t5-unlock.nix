{ lib, pkgs, ... }:

let
  unlock-t5-root = pkgs.writeShellApplication {
    name = "unlock-t5-root";
    runtimeInputs = with pkgs; [
      systemd
      coreutils
      util-linux
    ];
    text = ''
      systemd-cryptsetup attach "t5_luks_mar" "/dev/disk/by-uuid/b12e4d32-831b-4ee6-8201-3c4348c81458" none fido2-device=auto
      mkdir -p "/run/media/mar/t5-mar"
      mount "/dev/mapper/t5_luks_mar" "/run/media/mar/t5-mar"
      echo "Mounted at /run/media/mar/t5-mar"
    '';
  };

  lock-t5-root = pkgs.writeShellApplication {
    name = "lock-t5-root";
    runtimeInputs = with pkgs; [
      systemd
      util-linux
    ];
    text = ''
      umount "/run/media/mar/t5-mar"
      systemd-cryptsetup detach "t5_luks_mar"
      echo "Locked and safe to unplug"
    '';
  };

  t5-open = pkgs.writeShellScriptBin "t5:open" ''
    exec /run/wrappers/bin/doas "${unlock-t5-root}/bin/unlock-t5-root"
  '';

  t5-close = pkgs.writeShellScriptBin "t5:close" ''
    exec /run/wrappers/bin/doas "${lock-t5-root}/bin/lock-t5-root"
  '';
in
{
  imports = [ ./yubikey.nix ];
  environment.systemPackages = [
    t5-open
    t5-close
  ];

  security.doas.extraRules = lib.mkAfter [
    {
      users = [ "mar" ];
      cmd = "${unlock-t5-root}/bin/unlock-t5-root";
      args = [ ];
      noPass = true;
    }
    {
      users = [ "mar" ];
      cmd = "${lock-t5-root}/bin/lock-t5-root";
      args = [ ];
      noPass = true;
    }
  ];
}
