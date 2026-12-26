{
  pkgs,
  inputs,
  lib,
  config,
  ...
}:
{
  imports = [
    ./services.nix
    ./metrics.nix
    ./wren.nix
    ../../modules/garmadon-builder.nix
    "${inputs.nixpkgs}/nixos/modules/installer/sd-card/sd-image-aarch64.nix"
    inputs.nixos-hardware.nixosModules.raspberry-pi-5
  ];

  networking.hostName = "Cubchoo";
  networking.networkmanager.wifi.powersave = false;
  networking.networkmanager.enable = true;
  networking.wireless = {
    enable = true;
    extraConfig = "country=NL";
  };
  hardware.firmware = [ pkgs.wireless-regdb ];
  services.tailscale.enable = true;

  time.timeZone = "Europe/Amsterdam";
  boot = {
    kernelPackages =
      let
        kernelPkgs = inputs.nixpkgs-cubchoo-kernel.legacyPackages.${pkgs.stdenv.hostPlatform.system};
        recipe = inputs.nixos-hardware-cubchoo-kernel.outPath + "/raspberry-pi/common/kernel.nix";
      in
      kernelPkgs.linuxPackagesFor (kernelPkgs.callPackage recipe { rpiVersion = 5; });
    supportedFilesystems = {
      ext4 = true;
      vfat = true;
      zfs = lib.mkForce false;
    };
    # boot.initrd.includeDefaultModules = lib.mkForce false;
    initrd.allowMissingModules = true;
    kernel.sysctl = {
      "net.ipv4.ip_unprivileged_port_start" = 70;
    };
    initrd.availableKernelModules.dw-hdmi = lib.mkForce false;
  };
  # The sd-image module declares /boot/firmware as noauto, so the firmware
  # activation script skipped it and config.txt never received dtparam changes.
  # Mount it at boot so hardware.raspberry-pi.firmware can stage the generated
  # config.txt (fan hysteresis) and U-Boot/DTB files.
  fileSystems."/boot/firmware".options = lib.mkForce [
    "nofail"
    "fmask=0077"
    "dmask=0077"
  ];

  hardware.raspberry-pi = {
    firmware = {
      enable = true;
      uboot.enable = true;
    };

    configtxt.settings = {
      all = {
        dtparam = [
          "audio=on"
          "i2c_arm=on"
          # Keep the first fan stage running until 40 C after starting at 50 C.
          "fan_temp0_hyst=10000"
        ];
        dtoverlay = [
          "vc4-kms-v3d"
          "disable-bt"
        ];
        arm_boost = true;
      };
      pi5.arm_freq = 2400;
    };
  };

  fileSystems."/cubchoo" = {
    device = "/dev/disk/by-label/cubchoo-data";
    fsType = "ext4";
    options = [
      "users"
      "nofail"
      "exec"
      "noatime"
    ];
  };

  environment.systemPackages = with pkgs; [
    neovim
    micro
  ];
  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };
  services.openssh = {
    enable = true;
  };

  programs.mosh.enable = true;
  security.doas.enable = true;
  security.sudo.enable = false;
  security.doas.extraRules = [
    {
      users = [
        "mar"
        "root"
      ];
      keepEnv = true;
      noPass = true;
    }
  ];

  # Set a password on the image generated with `nix build .#nixosConfigurations.Cubchoo.config.system.build.sdImage`.
  sdImage.compressImage = false;

  # Backups
  systemd.services.backups = {
    description = "Backups";
    after = [
      "network-online.target"
      "tailscaled.service"
      "postgresql.service"
    ];
    wants = [ "network-online.target" ];
    confinement.enable = lib.mkForce false;
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      MemoryHigh = "4G";
      MemoryMax = "6G";
      ProtectHome = lib.mkForce false;
      ExecStart = pkgs.writeShellScript "backups" ''
                        set -euo pipefail

                        # Serialize with the proxy timer before stopping the node.
                        exec 9>/run/lock/cubchoo-radicle-backup.lock
                        ${pkgs.util-linux}/bin/flock -x 9

                        # Avoid competing for network bandwidth. Leave Radicle stopped;
                        # Mar starts it again manually when needed.
                        echo "Stopping radicle-node before backups (if running)..."
                        ${pkgs.systemd}/bin/systemctl stop radicle-node.service
                        if ${pkgs.systemd}/bin/systemctl is-active --quiet radicle-node.service; then
                          echo "radicle-node is still active; refusing to start backups" >&2
                          exit 1
                        fi

                        echo "Dumping PostgreSQL databases..."
                        mkdir -p /cubchoo/database-dump
                        ${pkgs.postgresql}/bin/pg_dumpall -U postgres > /cubchoo/database-dump/all-databases.sql.tmp
                        mv /cubchoo/database-dump/all-databases.sql.tmp /cubchoo/database-dump/all-databases.sql

                        echo "Creating deduplicated snapshots..."
                        restic_common=(
                		  "/cubchoo"
                		  # "/home/mar/.dotfiles"
                		  "/var/lib/nextcloud/config"
                		  "/var/lib/nextcloud/store-apps"
                        )

                        restic_excludes=(
                		  -e "/cubchoo/backups"
                		  -e "/cubchoo/nextcloud/data/*/files/Music/"
                		  -e "/cubchoo/music/"
                          -e "/cubchoo/.Trash-*/"
                          -e "*.part"
                          -e "/cubchoo/nextcloud/data/*/files_versions/Music/"
                          -e "/cubchoo/nextcloud/data/*/files_trashbin/"
                          -e "/cubchoo/nextcloud/data/appdata_*/preview/"
                        )

                        echo "Creating local snapshots..."
                        ${pkgs.restic}/bin/restic -r /cubchoo/backups -p /home/mar/resticpassword --verbose=2 \
                        backup "''${restic_common[@]}" "''${restic_excludes[@]}"

                        echo "Creating remote snapshots..."
                        ${pkgs.restic}/bin/restic -r sftp:mar@frigometri:/home/mar/backups --verbose=2 \
                        -p /home/mar/resticpassword \
                        backup "''${restic_common[@]}" "''${restic_excludes[@]}"
                        

                        echo "Pruning old snapshots..."
                        ${pkgs.restic}/bin/restic -r /cubchoo/backups -p /home/mar/resticpassword forget --keep-daily 14 --prune
        		        ${pkgs.restic}/bin/restic -r sftp:mar@frigometri:/home/mar/backups -p /home/mar/resticpassword forget --keep-weekly 4 --keep-daily 2 --prune


                        transcode_tree() {
                        local src_root="$1"
                        local dst_root="$2"

                        [ -d "$src_root" ] || return 0

                        find "$src_root" -type f | while IFS= read -r src_file; do
                        local rel_path="''${src_file#"$src_root"/}"
                        local rel_dir
                        rel_dir="$(dirname "$rel_path")"
                        local base_name
                        base_name="$(basename "$src_file")"
                        local ext="''${base_name##*.}"
                        local stem="''${base_name%.*}"
                        local ext_lower="''${ext,,}"

                        mkdir -p "$dst_root/$rel_dir"

                        if [ "$ext_lower" = "flac" ]; then
                ${pkgs.rsync}/bin/rsync -hrvPt --update --size-only "$src_file" "$dst_root/$rel_dir/"
                else
                local target_flac="$dst_root/$rel_dir/$stem.flac"
                # Only re-encode if target FLAC does not exist and if source isn't a stray albumart
                if [ ! -e "$target_flac" ] && [ "$ext_lower" != "jpg" ] && [ "$ext_lower" != "lrc" ]; then
                echo "Transcoding to FLAC: $rel_path"
                 ${pkgs.ffmpeg}/bin/ffmpeg -nostdin -loglevel error -y -i "$src_file" -c:a flac "$target_flac.tmp.flac"
                mv "$target_flac.tmp.flac" "$target_flac"
        else
                echo "$rel_path needs no transcode."
                fi
                fi
                done
                }

                echo "Collecting and transcoding music"
                        mkdir -p /cubchoo/music/mar /cubchoo/music/lily
                        transcode_tree "/cubchoo/nextcloud/data/mar/files/Music" "/cubchoo/music/mar"
                        transcode_tree "/cubchoo/nextcloud/data/Lily/files/Music" "/cubchoo/music/lily"

                        chmod -R u+rwX,go+rX /cubchoo/music/

                        echo "Uploading FLAC music to Frigometri..."
                        ${pkgs.rsync}/bin/rsync --bwlimit=400 -hrvPt --update --size-only \
                        --include='*/' \
                        --include='*.flac' \
                        --exclude='*' \
                        /cubchoo/music/ frigometri::music/
      '';
    };
  };

  systemd.timers.backups = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 7:30:00";
      Persistent = true;
    };
  };

  system.stateVersion = "26.05";
}
