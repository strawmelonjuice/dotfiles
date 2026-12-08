{
  config,
  inputs,
  modulesPath,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    (modulesPath + "/virtualisation/proxmox-lxc.nix")
    (inputs.nixpkgs-sharkey.outPath + "/nixos/modules/services/web-apps/sharkey.nix")
    # Retain the current nixpkgs compatibility checks except for the removal
    # marker for the one module imported above.
    (import (modulesPath + "/rename.nix") {
      lib = lib // {
        mkRemovedOptionModule = path: message:
          if path == [ "services" "sharkey" ] then { } else lib.mkRemovedOptionModule path message;
      };
    })
  ];
  disabledModules = [ "rename.nix" ];
  nixpkgs.config.permittedInsecurePackages = [
    "pnpm-10.34.0"
  ];
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    sandbox = false;
  };
  programs.mosh.enable = true;
  networking.firewall.enable = false;
  proxmoxLXC = {
    manageNetwork = false;
    privileged = false;
  };
  boot.binfmt.emulatedSystems = lib.mkForce [ "aarch64-linux" ];
  virtualisation.containers.enable = true;
  virtualisation = {
    podman = {
      enable = true;

      # Create a `docker` alias for podman, to use it as a drop-in replacement
      dockerCompat = true;

      # Required for containers under podman-compose to be able to talk to each other.
      defaultNetwork.settings.dns_enabled = true;
    };
  };

  services.rsyncd = {
    enable = true;
    settings = {
      globalSection = {
        uid = "root";
        gid = "root";
        "use chroot" = "no";
        "max connections" = 4;
      };
      sections.backups = {
        path = "/home/mar/backups";
        "read only" = "no";
        comment = "Main backup archive storage";
      };
      sections.music = {
        path = "/home/mar/music";
        "read only" = "no";
        comment = "Music library storage";
      };
    };
  };
  security.pam.services.sshd.allowNullPassword = true;
  services.fstrim.enable = false; # Let Proxmox host handle fstrim
  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PermitRootLogin = "yes";
      PasswordAuthentication = false;
      PermitEmptyPasswords = "no";
    };
  };
  services.caddy = {
    enable = true;
    virtualHosts = {
      ":9999/ask".extraConfig = ''
          @domain query domain=abc.mar.ollie.earth domain=sharkey.mar.ollie.earth domain=fonts.mar.ollie.earth
          handle @domain {
        	respond 200
          }
          respond 403
      '';
      "http://fonts.mar.ollie.earth".extraConfig = ''
        	header Access-Control-Allow-Origin "*"

        	@options {
        	   method OPTIONS
        	}
        	handle @options {
        	   header Access-Control-Allow-Origin "*"
        	   header Access-Control-Allow-Methods "GET, POST, PUT, PATCH, DELETE, OPTIONS"
        	   header Access-Control-Allow-Headers "*"
        	   header Access-Control-Max-Age "3600"
        	   respond "" 204
        	} 
        	reverse_proxy localhost:39936
      '';
      "http://sharkey.mar.ollie.earth".extraConfig = ''
        	reverse_proxy localhost:39933
      '';
      "http://abc.mar.ollie.earth".extraConfig = ''
        	handle /literally-anything* {
        		respond "somethign else"
        	}
        	respond "goob"
      '';
    };
  };
  virtualisation.oci-containers = {
    backend = "podman";
    containers = {
      "fonts-proxy" = {
        image = "docker.io/strawmelonjuice/fonts-proxy:1.1.2";
        autoStart = true;
        ports = [
          "39936:8080"
        ];

      };
      # Matrix ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
      # https://continuwuity.org/deploying/docker.html#caddy-using-caddyfile
      matrix-main = {
        autoStart = true;
        ports = [
          "18008:8008"
        ];
        image = "forgejo.ellis.link/continuwuation/continuwuity:latest-maxperf";
        environment = {
          CONTINUWUITY_SERVER_NAME = "matrix.strawmelonjuice.com";
          CONTINUWUITY_DATABASE_PATH = "/var/lib/continuwuity";
          CONTINUWUITY_ADDRESS = "0.0.0.0";
          CONTINUWUITY_PORT = "8008";
          CONTINUWUITY_WELL_KNOWN__SERVER = "matrix.strawmelonjuice.com:443";
          JEMALLOC_SYS_WITH_LG_PAGE = "14";
        };
        volumes = [
          "/home/mar/continuwuity-old-db:/var/lib/continuwuity"
          "${builtins.toFile "resolv.conf" ''
            nameserver 1.0.0.1
            nameserver 1.1.1.1
          ''}:/etc/resolv.conf"
        ];
      };
    };
  };
  services.sharkey = {
    enable = true;
    package =
      (import inputs.nixpkgs-sharkey {
        system = pkgs.stdenv.hostPlatform.system;
        # Carry over Frigometri's existing exception for Sharkey's build tool.
        config.permittedInsecurePackages = [ "pnpm-10.34.0" ];
      }).sharkey;
    settings = {
      url = "https://sharkey.mar.ollie.earth/";
      port = 39933;
      address = "127.0.0.1";
    };
    # setupMeilisearch = true;
    setupPostgresql = true;
    setupRedis = true;
  };

  # supress sytemd units that dont work because of lxc
  systemd.suppressedSystemUnits = [
    "dev-mqueue.mount"
    "sys-kernel-debug.mount"
    "sys-fs-fuse-connections.mount"
  ];
  # Cache DNS lookups to improve performance
  # services.resolved = {
  #   # extraConfig is deprecated. Commented out the entire service for now.
  #   extraConfig = ''
  #     Cache=true
  #     CacheFromLocalhost=true
  #   '';
  # };

  # start tty1 on serial console
  systemd.services."getty@tty1" = {
    enable = true;
    wantedBy = [ "getty.target" ]; # to start at boot
    serviceConfig.Restart = "always"; # restart when session is closed
    serviceConfig.ExecStart = [
      ""
      "@${pkgs.util-linux}/sbin/agetty agetty --login-program ${config.services.getty.loginProgram} --noclear --keep-baud %I 115200,38400,9600 $TERM"
    ];
  };

  services.tailscale.enable = true;

  system.stateVersion = "25.05";

  users.users.mar = {
    extraGroups = [
      "wheel"
      "networkmanager"
      "sudo"
      "docker"
    ];
    uid = 1001;
    subUidRanges = [
      {
        startUid = 165536;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 165536;
        count = 65536;
      }
    ];
  };
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    initdbArgs = [
      "--encoding=UTF-8"
      "--lc-collate=C"
      "--lc-ctype=C"
    ];

    settings = {
      max_connections = 20;
      superuser_reserved_connections = 3;
      shared_buffers = "4096MB";
      work_mem = "32MB";
      maintenance_work_mem = "420MB";
      effective_cache_size = "11GB";
      random_page_cost = 4;
      shared_preload_libraries = "pg_stat_statements";
      track_io_timing = "on";
      wal_level = "replica";
      checkpoint_timeout = "15min";
      checkpoint_completion_target = 0.9;
      max_wal_size = "1024MB";
      archive_mode = "on";
      archive_command = "/bin/true";
    };
  };
  programs.fish.enable = true;
  environment.systemPackages = with pkgs; [
    jj
    # coreutils
    uutils-coreutils-noprefix
    neovim
    git
    podman
    podman-compose
    wget
  ];
  security.doas.enable = true;
  security.sudo.enable = false;
  security.doas.extraRules = [
    {
      users = [
        "mar"
        "root"
      ];
      keepEnv = true;
      # In a server this may not be wise ;)
      # noPass = true;
    }
  ];

  # Autobuilding cubchoo
  systemd.services.autorebuilder = {
    description = "Auto rebuilds servers";
    after = [
      "network-online.target"
      "tailscaled.service"
      "postgresql.service"
    ];
    wants = [ "network-online.target" ];
    confinement.enable = lib.mkForce false;
    path = with pkgs; [
      nixos-rebuild
      git
      openssh
      config.nix.package
    ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      ProtectHome = lib.mkForce false;
      ExecStart = pkgs.writeShellScript "rebuild-cubchoo" ''
        set -euo pipefail
        nixos-rebuild switch --target-host root@cubchoo --flake "git+https://forge.strawmelonjuice.nl/strawmelonjuice/dotfiles.git#Cubchoo"
        nixos-rebuild switch --flake "git+https://forge.strawmelonjuice.nl/strawmelonjuice/dotfiles.git#frigometri"
      '';
    };
  };

  systemd.timers.autorebuilder = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "15min";
      OnUnitActiveSec = "3d";
    };
  };

}
