{
  description = "Mar's dotfiles for nix :3";

  inputs = {
    # Update these together deliberately for Cubchoo's Raspberry Pi kernel.
    nixpkgs-cubchoo-kernel.url = "github:nixos/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
    nixos-hardware-cubchoo-kernel = {
      url = "github:NixOS/nixos-hardware/14eac95b1e36fede3d2c7e4f4c659b2ceb5307c1";
      flake = false; # Only the Pi kernel recipe; use the usual hardware modules below.
    };
    # Temporary compatibility pin for Frigometri’s Sharkey module and package.
    nixpkgs-sharkey.url = "github:NixOS/nixpkgs/1c89083e451e891152365b799595cf7790a43325";
    nixpkgs-2605 = {
      url = "github:nixos/nixpkgs/nixos-26.05";
    };
    nixpkgs = {
      url = "github:nixos/nixpkgs/nixos-unstable";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helix = {
      url = "github:helix-editor/helix/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    niri = {
      url = "github:sodiboo/niri-flake";
    };
    rad-portable.url = "git+https://seed.strawmelonjuice.nl/z2nwKQD8V1bhozD9ZiZi8SGifbYmx.git";
    sable.url = "git+https://git.sable.moe/SableClient/sable-next?ref=refs/tags/latest";
    # ./home/modules/niri/noctalia.nix is not in use.
    # noctalia = {
    #   url = "github:noctalia-dev/noctalia-shell";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
    # ./home/modules/librewolf.nix is not in use.
    # firefox-addons = {
    #   url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
    # No follows: with its own nixpkgs it's the same build as in cache.peoni.es, so it's
    # downloaded and not compiled.
    puppy-toetaps.url = "git+https://vcs.peoni.es/puppy/citrine.git?ref=mistress";
    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    direnv-instant.url = "github:Mic92/direnv-instant";
    # No follows here either, so it's downloaded from cache.peoni.es.
    puppyvanity.url = "git+https://vcs.peoni.es/puppy/puppyvanity.git?ref=mistress";
    puppyherd = {
      url = "git+https://vcs.peoni.es/puppy/puppyherd.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-2605,
      home-manager,
      ...
    }@inputs:
    let
      nixpkgsConfig = {
        permittedInsecurePackages = [
          # I don't have private repositories
          "radicle-node-1.11.0"
        ];
        allowUnfree = true;
      };

      nixpkgsOverlays = [
        (final: prev: {
          stable = import nixpkgs-2605 {
            system = prev.stdenv.hostPlatform.system;
            config = {
              allowUnfree = true;
            };
          };
          inherit (prev.lixPackageSets.stable)
            nixpkgs-review
            nix-eval-jobs
            nix-fast-build
            colmena
            ;
        })
      ];

      mkPkgs =
        system:
        import nixpkgs {
          inherit system;
          config = nixpkgsConfig;
          overlays = nixpkgsOverlays;
        };

      # This config truly applies to all systems.
      globalNixOsConfig =
        { pkgs, ... }:
        {
          nixpkgs = {
            config = nixpkgsConfig;
            overlays = nixpkgsOverlays;
          };
          nix = {
            package = nixpkgs.lib.mkForce pkgs.lixPackageSets.stable.lix;
            settings.experimental-features = [
              "nix-command"
              "flakes"
            ];
            # Finished builds of puppymusic
            settings.substituters = [ "https://cache.peoni.es" ];
            settings.trusted-public-keys = [ "cache.peoni.es-1:kJA/YaJo8a4Gszyk716t+Ud5VjpHFoKqqk7SPtSjrtM=" ];
            gc = {
              automatic = true;
              dates = "daily";
              options = "--delete-older-than 7d";
            };
            settings.auto-optimise-store = true;
          };
          boot.binfmt.emulatedSystems = nixpkgs.lib.optionals (
            pkgs.stdenv.hostPlatform.system != "aarch64-linux"
          ) [ "aarch64-linux" ];
          environment = {
            systemPackages = with pkgs; [
              jj
              # coreutils
              uutils-coreutils-noprefix
              git
              restic

              btop
              inputs.puppyvanity.packages.${pkgs.stdenv.hostPlatform.system}.default
            ];
            shellInit = ''
              export GPG_TTY=$(tty)
            '';

            pathsToLink = [
              "/share/zsh"
              "/share/fish"
            ];
          };
          services.tailscale.enable = true;
          users.users = {
            puppy = {
              isNormalUser = true;
              description = "Lily";
              openssh.authorizedKeys.keys = [
                "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHLxF2wpGBH/E27mEWV4cR4MdyLGR0ft1Bgs2W2fFT/D cardno:24_246_504"
              ];
            };
            mar = {
              isNormalUser = true;
              description = "MLC Bloeiman";
              openssh.authorizedKeys.keys = [
                # Yubikeys
                "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIJcIWHOpK3xwuCkqhqw+sTh++lVF2xLa4szixk81TWYRAAAAHHNzaDpzc2hfc3RyYXdtZWxvbmp1aWNlX21haW4= ssh:ssh_strawmelonjuice_main"
                "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIJkLyzUpgECLzHslD8Bj0pSM9Mkqq7xam6c9XswlEmicAAAAIXNzaDpzc2hfc3RyYXdtZWxvbmp1aWNlX2JhY2t1cF8xRA== ssh:ssh_strawmelonjuice_backup_1D"

                # New device keys (December 2026)
                "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAMarOv9oH3HoGNjinZp3dMT1wIMXj+Ub6hU1qZTV32Z+cPIzfruHBDnt7lV56HU5qQY+U0zYI32fy+N50pLGNEfg3CKyN/eN8YnC8hCEgvcur1pzthtw1gDuHctix6sSXOJN/igdKJKeKBXkpuc3CSkAM3fTESB+76L+wffz4FV3q7+UOnT834w1H/pE/+5Tb1rvi+uRR5YYtaX2b9ehLunhPWBj48TjMMLW/79tk/3ZFJ6i0O5aKOzsYpRYyXrZ4n5hoOMFdcQq9o5hvXy1eMdqybNs7DPnLaA+O3A8uPX+4rC2baI2D81B5Vf2ZHPxgqmZbsqif1VeFM9EPzMaKQjIiAoTq3HrrLpzkla7jKn+f+b5pHuxAgtsSJ9vUoAmLJxqwVN6pfR7yM/dbOpgthV65815rzw5GuvguJpG2vSMcU3DT+emFlPuYPGXSOoLvT8qZGX/MmZwnBLxHp8ETThYbxV1otlxWXfiwfiKfZJyyoKxmX9tT2xgQnWEr3lm+lrZ5qNTg12O04NI673maDg/wX+ApeED0P13dcCV0ugbxOQhP6rwogwG4qdgwdK6g7gVC0NTAFRdR7rgwuzaRyl4MR4slk4VUxps8K/Nuzdy7pDI4FPYFEV+9Z2h+DRLH/T6fqCErtfQj/lpAJG/U6eXPH3ZQlMpHWuJQN3PT8jkiRHSRdqYK7uMm1DzHhvwnYGGOAGRbZWeppf6porvDvoy+2TQVjBYwZKDRJJTX9MtsDs+AswvN2C8oQe1pQTl9KGY/DT3bTG+jNRvsk06f4KFaJ9jcMErprWKT8LqGtL/AivwgUtTHx93T+ttGQuoVUV1bM2+wygeyGa4Yketat5oUulaWSAEKamsfD81ih5wCywNjvn/ZcnUfUz1JUN3d5r4mORWpimS90G89M1Lj2QhxC1NC9NUYnKdOsi8bVgHC4zN8q4aMn0cCeghPSjRPswu9UjSv1nog0/amTUfF+KZM/UbB+SMJYoL5r3KYNDhsCIOjUe7k9VkbhbgjeIHYFSjTZMtv/qlQ0IvGIogtmbls9dCrLCMNK5SqGkXJuKs1kQNHYXWQdUYgFdvx7VgkDm8giOgf5Jm6rYh2iju5NsPnP8QZTYXQvcMBJaJ/BQwLS8Vi3zhWnufZNwb2nybm481dJDy7/F+AjqA1k3e3YwtRjP9NmB3isxAneQBQUDXFBUmy+tUNXqc7Y2oH/h3ZVLxxWTJNsDJxrR5S0e/1r5UaMzPVWG82Xf5cUItfbK8azow088WNtUj9rB3B6LmKKrRLjnHcIPFZdvJXy0yWy/Yx4WWHbubZlL6pb4lu3VfkQdcrd7L6nVJ563nEPf1CBVor/e8Ai1sdbwMsSOCWlzdifkuRVM9ydfyDDdqGLBDom0giuP4DhCgrVe4YNIm828IHVrCqfc1VwuDOa6xn0ysmQvXu8Wf0tiXe3OsAxvFPz+9gG6sv1/I90KEE1PYLGwXjTiMkhxjoddOf/uLcsTS9LHMjWhggqyHg3ElUT0hK6PSBwbrdaa+ODQp6zKCU6koFs4UK5HbQkRvzkc7KTKahnOoYn/tikes5sq5+6Ms6MpI2+rRnnKOU5mgpDBvBKTNpT34/yPTGoaaGOvB/Tb5xG6C0nvscCrjgtnA6pB94456QjBCR9pyDmgu3Xbg7eIBA7+xzLRaVgdzXXCG5bs3MOwQXiUes79ttI8116rm4Nlwh3ejo7YJaGP4/xK1Lrc3qfrBpv7m/yPdhqa0tl80PcpI+v1nslSeyd9VHvlD0LXil7NB/EcC5qwv/kgTl Samurott device key"
                "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAdKStbLng0auOZY0FRDvYMkjN4iPmkdh0Ca6HGMaryE7wvgcYUbgyJy3780q4d8BEwTVsU0NQSxvYQSI4rAQQhMoLqBzZ8KjHRuJc14r1yrcFOOcI5WIBhEDJY1yJHqlRokQJLY1pAo3hNqoZ0le00/ZaOOlHCMkAavap15LbjhBvmFNEabMqqOQ5fLUeGqlhLPTQCu/52ELnNLRF8mNUaMs3gnLI5nT2oE682Hf6OUowsBdFOerDtLn4jcA+hjNe5tl+ru2ox6k74aRYbs3nsHHotWcVsbNF60B9j266ElYc/OyXgIMSyryFxO5WrMAAHg5HHoTgDcTKdwQqTVFH+FI6SIEk72HbpcvMAogHH1QheO8c7+FR+ru+piY6Cp5v4o1WehbWXYVtzuuPLow3f2TmGW5/vk4x7MIj0lqT0JyHm8rSlbDB0oaitYtR7TSitdKsy4aa3KtB1o20Mrpu5aVIBsxkaXA3vJ+HPEYSaxNi/WR4tv9YQSS6XouSt6wFdRIuUt4Us5bK8kja8vn8baqMNq5klfUJkicr0LzSJcLFXwkENhXzqaGjKVNgarHA/GJO3D/A1H1gaulrDOhLSSpZDh4CIXV9yLDfVXSoEFon0MybPn1QZUHbFPCaShfK7SlnENeDelGjH8u9wed6KS93wGOI51d56/pWk/CX/oV0fUM58rB9XH8sk8c7oJHEomIkODSl1GJBNlUrepYGVDGgXrXQeE1Bw0kgvjUNKf+8y/bgMdTc5YHmDcgpORWmb1ZJ0azbGVBoK+drdyylbeqfHw8ib7wJWPGN3NSHV2MLSgtldOWdSUUU955gqdY1bIJoyvw4B8g5Vepy5s7UIM1qT5VbTOP7n9j0V26BqGaU9tzd8cE1BfYP+wI01Hqc+refehUKEXq70xAm0+DfuVZrLBJAg6aI9IwcvckxFzyEyZxxpI2xjsMhoQFDn9aEWtO0PrQuHKoOLJzbUwHnFPblDPC94rcRfzOwFtKVsPSoEXvt3BezsPr7Tp285iIG/QtasV4iNk86o2dA8CiUI/UK2VCDO1lRfyJilqKi1E3B//GgeLKQEyEw2Iq4bc7v1ZJrgg0Noh8uecbX2O8DtzCXgfr2LExNMKCqDkAMDRexupaXAiAm029VKYp10UtsoMGJ02i/TJ9MCMlDnOCqrmHKbrW66biW7/jpDofT9tB1mOU3O7FeVP8mTm81/z2D8k36B6B54XC84o2v9mARqh9k0PRMDYWTti43xZaURvj9u+0HkPf671+Rx7lAM5NZ/6qDKHL9f8DHz9jv5bmMoGwHBeryF47fzQSsV8bL86pV1+Kx+82lipIWQScJksXH5M31yBwNvZOa0tZ8wSeJaOWpTAQZ0WGcfflRxIy6ZLZPgVPIcOIcv2ZoHSppolb/3Csvo5PhxqS6uYFHZlYBrxPaYr78B8/Z+3WX5O8quDoJW4zG/J4pkXCulX85pix1oiT0tJ//41PrNvDVF3lyScqqL/YFTGkxOuWq8mhuSSNV2VKQebhXTFT9PQx3fv5OVjGC0OJKkX4ZsfptiqzpiIlWMDatSCP5FjXhX9Eztw9KDRvNpopN+dw8QJET5yyfkof+53oPpQOcNyCybAlRogxwqYb51H39dWSuqC8TrcwdHT+Xc8s4JxsKKD7T7g/XlglmcCd68e1CEJhnkCfsT/Jgic+BGZD42kDt07w36g/JpOOe7Z/QufdafNVoNKDMkTT+sflTwWlC5S6dBK+nryATQW3N7uzGFQklovY5C9HEEkD4gQ7PE2Y8v9i5kD/m Fennekin device key"

                # Older backup key, just in case
                "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAoQBb5B3iDgdRb+rFwK1t3C6nDW9JTpDGvATnxdTVXZ Backup server management key"
              ];
              shell = pkgs.fish;
              extraGroups = [
                "networkmanager"
                "wheel"
              ];
              packages = with pkgs; [
                # Yubikey :3
                pinentry-qt
                polkit_gnome

              ];
            };
          };
          programs = {
            fish.enable = true;
            nix-ld.enable = true;
            nix-ld.libraries = with pkgs; [
              # Add any missing dynamic libraries for unpackaged programs
              # here, NOT in environment.systemPackages
              gcc
            ];
            mosh.enable = true;
            gnome-disks.enable = true;
          };
          security = {
            doas.enable = true;
            sudo.enable = false;
            doas.extraRules = [
              {
                users = [
                  "mar"
                  "puppy"
                  "root"
                ];
                keepEnv = true;
                persist = true;
              }
            ];
          };
        };

      # Helper function to get home modules
      getHomeModules =
        configName: hostname:
        if configName == "hostname" || configName == "default" then
          [
            # System brings it's own mixture of configs.
            ./systems/configurations/${hostname}/hm.nix
          ]
        else
          [
            # A mixture has been selected:
            ./home-manager/configurations/${configName}.nix
          ]
          # And the system can tweak it if needed:
          ++ nixpkgs.lib.optional (builtins.pathExists ./systems/configurations/${hostname}/hm.nix) ./systems/configurations/${hostname}/hm.nix;

      # Helper function to create system configs easily
      defineSystem =
        {
          HMconfigName,
          hostName,
          architecture,
        }:
        let
          hostname = hostName;
        in
        nixpkgs.lib.nixosSystem {
          system = architecture;
          specialArgs = { inherit inputs hostname; };

          modules = [
            ./systems/configurations/${hostname}/system.nix
            globalNixOsConfig
          ]
          ++ nixpkgs.lib.optionals (HMconfigName != "disable") [
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = { inherit inputs hostname; };
              home-manager.users.mar.imports = getHomeModules HMconfigName hostname;
            }
          ];
        };

      # Helper function for standalone Home Manager
      defineHome =
        {
          configName,
          hostName,
          architecture,
        }:
        let
          hostname = hostName;
          pkgs = mkPkgs architecture;
        in
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = { inherit inputs hostname; };
          modules = getHomeModules configName hostname;
        };
    in
    {
      nixosConfigurations = {
        Fennekin = (
          defineSystem {
            hostName = "Fennekin";
            architecture = "x86_64-linux";
            HMconfigName = "workstation";
          }
        );
        Samurott = (
          defineSystem {
            hostName = "Samurott";
            architecture = "x86_64-linux";
            HMconfigName = "workstation";
          }
        );
        Ponyta = (
          defineSystem {
            hostName = "Ponyta";
            architecture = "x86_64-linux";
            HMconfigName = "workstation";
          }
        );
        frigometri = (
          defineSystem {
            hostName = "frigometri";
            architecture = "x86_64-linux";
            HMconfigName = "default";
          }
        );
        Tepig = (
          defineSystem {
            hostName = "Tepig";
            architecture = "x86_64-linux";
            HMconfigName = "workstation";
          }
        );
        Cubchoo = (
          defineSystem {
            hostName = "Cubchoo";
            architecture = "aarch64-linux";
            HMconfigName = "default";
          }
        );
      };

      homeConfigurations = {
        Fennekin = (
          defineHome {
            hostName = "Fennekin";
            architecture = "x86_64-linux";
            configName = "workstation";
          }
        );
        Samurott = (
          defineHome {
            hostName = "Samurott";
            architecture = "x86_64-linux";
            configName = "workstation";
          }
        );
        Ponyta = (
          defineHome {
            hostName = "Ponyta";
            architecture = "x86_64-linux";
            configName = "workstation";
          }
        );
        frigometri = (
          defineHome {
            hostName = "frigometri";
            architecture = "x86_64-linux";
            configName = "default";
          }
        );
        Cubchoo = (
          defineHome {
            hostName = "Cubchoo";
            architecture = "aarch64-linux";
            configName = "default";
          }
        );
        Tepig = (
          defineHome {
            hostName = "Tepig";
            architecture = "x86_64-linux";
            configName = "workstation";
          }
        );

        Samurott-win = (
          defineHome {
            hostName = "Samurott-win";
            architecture = "x86_64-linux";
            configName = "wsl";
          }
        );
        Ponyta-win = (
          defineHome {
            hostName = "Ponyta-win";
            architecture = "x86_64-linux";
            configName = "wsl";
          }
        );
      };
    };
}
