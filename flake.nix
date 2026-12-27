{
  description = "caboodle: every machine Shane runs";

  inputs = {

    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-gotenberg8 = {
      url = "github:nixos/nixpkgs/2786a2a72088ecf32aea5b3ec52099e6a7cff78f";
      flake = false;
    };
    nixpkgs-pocket-id2 = {
      url = "github:nixos/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6";
      flake = false;
    };

    colmena = {
      url = "github:stepbrobd/colmena";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.stable.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vex-brain = {
      url = "github:shaneplunkett/vex-brain";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim.url = "github:nix-community/nixvim";
    ardia = {
      url = "github:ardia-browser/ardia";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-config-private.url = "github:shaneplunkett/nix-config-private";
    ai-skills = {
      url = "github:shaneplunkett/ai-skills";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.vex-brain.follows = "vex-brain";
    };
    vex-code = {
      url = "github:shaneplunkett/vex-code";
      flake = false;
    };
    llm-agents.url = "github:numtide/llm-agents.nix/45e671b5e57bf058ad326399fb0d4ce017494d03";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    homebrew-core = {
      url = "github:homebrew/homebrew-core/1ea084aa93309f1e80eff5cf4609f04494724992";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask/346ec14cdf897b0eaa2c6963c921bb2297cd6fe1";
      flake = false;
    };
    omniwm = {
      url = "github:mst-mkt/omniwm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jovian = {
      url = "github:Jovian-Experiments/Jovian-NixOS";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nix-github-actions.follows = "";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia.url = "git+https://github.com/noctalia-dev/noctalia?ref=cachix&shallow=1";
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter";
    noctalia-plugins = {
      url = "github:shaneplunkett/noctalia-plugins";
      flake = false;
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    swmmplus = {
      url = "github:Revivedx/SWMMPlus/v1.4.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wallpapers = {
      url = "github:shaneplunkett/wallpapers";
      flake = false;
    };
  };
  outputs =
    {
      self,
      nixpkgs,
      colmena,
      agenix,
      nix-darwin,
      vex-brain,
      ...
    }@inputs:
    let
      workstationPkgs =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [ colmena.overlays.default ] ++ import ./pkgs/overlays.nix { inherit inputs; };
        };
      guest =
        module: host: settings:
        {
          imports = [
            module
            ./hosts/${host}.nix
          ];
        }
        // settings;
      incus = guest ./modules/incus.nix;
      linuxNodes = nixpkgs.lib.filterAttrs (
        _: node: node.config.deployment.systemType == "nixos"
      ) self.colmenaHive.nodes;
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "terraform";
              overlays = [ colmena.overlays.default ];
            }
          )
        );
    in
    {
      formatter = forAllSystems (
        pkgs:
        pkgs.writeShellApplication {
          name = "format";
          runtimeInputs = [
            pkgs.git
            pkgs.nixfmt
            pkgs.terraform
            pkgs.ruff
            pkgs.biome
            pkgs.shfmt
            pkgs.go
          ];
          text = ''
            cd "$(git rev-parse --show-toplevel)"
            git ls-files --cached --others --exclude-standard -z '*.nix' \
              | xargs -0 -r nixfmt
            terraform fmt -recursive terraform
            ruff format .
            biome format --write .
            git ls-files --cached --others --exclude-standard -z '*.sh' | xargs -0 -r shfmt -w
            git ls-files --cached --others --exclude-standard -z '*.go' | xargs -0 -r gofmt -w
          '';
        }
      );

      devShells = forAllSystems (
        pkgs:
        let
          cf = pkgs.writeShellScriptBin "cf" ''
            exec ${pkgs.nodejs_22}/bin/npx --yes cf@1.4.0 "$@"
          '';
          check = [
            pkgs.git
            pkgs.jq
            pkgs.nixfmt
            pkgs.statix
            pkgs.deadnix
            pkgs.terraform
            pkgs.tflint
            pkgs.biome
            pkgs.python3
            pkgs.ruff
            pkgs.mypy
            pkgs.shellcheck
            pkgs.shfmt
            pkgs.go
          ];
        in
        {
          default = pkgs.mkShell { packages = check; };

          full = pkgs.mkShell {
            packages =
              check
              ++ [
                cf
                pkgs.cloudflared
                pkgs.wrangler
                pkgs.nodejs_22
                pkgs.dnsutils
                pkgs.doggo
                pkgs.colmena
                agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
                pkgs.grafana-alloy
                pkgs.restic
                pkgs.rclone
                pkgs.uv
                pkgs.bun
                pkgs.pre-commit
              ]
              ++ nixpkgs.lib.optional pkgs.stdenv.hostPlatform.isDarwin pkgs.flock;

            shellHook = ''
              if hook="$(git rev-parse --git-path hooks/pre-commit 2>/dev/null)" && [ ! -e "$hook" ]; then
                pre-commit install >/dev/null || true
              fi
              unset hook
            '';
          };
        }
      );

      linuxHosts = builtins.attrNames linuxNodes;

      nixosConfigurations = linuxNodes // {
        incus-base = nixpkgs.lib.nixosSystem {
          modules = [
            ./modules/homelab.nix
            ./modules/nixos.nix
            ./modules/incus.nix
            { homelab.monitoring.enable = false; }
          ];
        };
      };

      darwinConfigurations = nixpkgs.lib.filterAttrs (
        _: node: node.config.deployment.systemType == "darwin"
      ) self.colmenaHive.nodes;

      hydraJobs = self.colmenaHive.toplevel;

      network =
        let
          inherit ((nixpkgs.lib.evalModules { modules = [ ./modules/devices.nix ]; }).config.homelab)
            gateway
            devices
            ;
          inherit (nixpkgs) lib;
          onLan = lib.filterAttrs (_: node: node.config.homelab.lanAddress != null) self.colmenaHive.nodes;
          forwardList = lib.concatLists (
            lib.mapAttrsToList (
              _: node:
              lib.mapAttrsToList (name: forward: {
                inherit name;
                inherit (forward) port protocol;
                ip = node.config.homelab.lanAddress;
              }) node.config.homelab.portForwards
            ) onLan
          );
          forwards =
            assert lib.assertMsg (
              lib.allUnique (map (forward: forward.name) forwardList)
              && lib.allUnique (map (forward: forward.port) forwardList)
            ) "Two hosts' homelab.portForwards share a name or a port.";
            forwardList;
        in
        {
          inherit gateway devices forwards;
          hosts = builtins.mapAttrs (_: node: node.config.homelab.lanAddress) onLan;
          guests = builtins.mapAttrs (_: node: node.config.homelab.guest) (
            lib.filterAttrs (_: node: node.config.homelab.guest != null) self.colmenaHive.nodes
          );
        };

      colmenaHive = colmena.lib.makeHive {
        meta = {
          nixpkgs = import nixpkgs {
            system = "x86_64-linux";
            overlays = [ colmena.overlays.default ];
          };
          nodeNixpkgs = {
            mini = workstationPkgs "aarch64-darwin";
            macbook = workstationPkgs "aarch64-darwin";
            macbook-air = workstationPkgs "aarch64-darwin";
            desktop = workstationPkgs "x86_64-linux";
            deck = workstationPkgs "x86_64-linux";
            code = workstationPkgs "x86_64-linux";
          };
          inherit nix-darwin;
          specialArgs = { inherit inputs vex-brain; };
        };
        defaults =
          {
            config,
            lib,
            name,
            ...
          }:
          {
            deployment.targetHost = lib.mkDefault (
              if config.homelab.tailscale.enable then name else config.homelab.lanAddress
            );
            deployment.tags = lib.mkDefault [ "deploy" ];
            homelab.deployedByRunner =
              lib.intersectLists [ "deploy" "deploy-after-dns1" ] config.deployment.tags != [ ];
            system.configurationRevision = self.rev or self.dirtyRev or null;
            imports = [
              ./modules/homelab.nix
              ./modules/devices.nix
              ./modules/services/tailscale/options.nix
              ./modules/services/backup/options.nix
            ];
          };

        nixosDefaults.imports = [
          ./modules/nixos.nix
          agenix.nixosModules.default
          ./modules/agenix
          ./modules/services/backup
          ./modules/services/alloy
          ./modules/services/tailscale
        ];

        darwinDefaults.imports = [
          ./modules/darwin
          agenix.darwinModules.default
          ./modules/agenix
        ];

        mini = {
          imports = [ ./hosts/mini.nix ];
        };

        macbook = {
          imports = [ ./hosts/macbook.nix ];
        };

        macbook-air = {
          imports = [ ./hosts/macbook-air.nix ];
        };

        desktop = {
          imports = [ ./hosts/desktop ];
        };

        deck = {
          imports = [ ./hosts/deck ];
        };

        monitoring = incus "monitoring" {
          homelab.lanAddress = "192.168.1.78";
          homelab.guest = {
            host = "cube";
            cores = 4;
            memory = 6144;
            disk = 40;
            mac = "BC:24:11:DD:65:EE";
          };
        };

        ingress = incus "ingress" {
          homelab.lanAddress = "192.168.1.149";
          homelab.guest = {
            host = "pve";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:42:4E:7D";
          };
        };

        dns1 = incus "dns" {
          homelab.lanAddress = "192.168.1.91";
          homelab.guest = {
            host = "pve";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:10:29:FC";
          };
        };

        dns2 = incus "dns" {
          homelab.lanAddress = "192.168.1.236";
          homelab.guest = {
            host = "cube";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:B3:E3:C3";
          };
          deployment.tags = [ "deploy-after-dns1" ];
        };

        plex = incus "plex" {
          homelab.lanAddress = "192.168.1.237";
          homelab.guest = {
            host = "cube";
            cores = 4;
            memory = 8192;
            disk = 100;
            mac = "BC:24:11:AA:D1:7C";
            mounts = {
              "/mnt/media" = "/mnt/media";
              "/data" = "/mnt/media";
            };
            devices = [
              {
                path = "/dev/dri/renderD128";
                gid = 303;
              }
            ];
          };
        };

        arr = incus "arr" {
          homelab.lanAddress = "192.168.1.90";
          homelab.guest = {
            host = "cube";
            cores = 4;
            memory = 8192;
            disk = 40;
            mac = "BC:24:11:25:4D:73";
            mounts."/mnt/media" = "/mnt/media";
          };
        };

        dlna = incus "dlna" {
          homelab.lanAddress = "192.168.1.66";
          homelab.guest = {
            host = "cube";
            cores = 1;
            memory = 512;
            mac = "BC:24:11:77:AD:79";
            mounts."/mnt/programs" = "/mnt/programs";
          };
        };

        gym = incus "gym" {
          homelab.lanAddress = "192.168.1.209";
          homelab.guest = {
            host = "pve";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:C4:3F:EC";
          };
        };

        rss = incus "rss" {
          homelab.lanAddress = "192.168.1.153";
          homelab.guest = {
            host = "pve";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:FD:C5:8A";
          };
        };

        photos = incus "photos" {
          homelab.lanAddress = "192.168.1.154";
          homelab.guest = {
            host = "cube";
            cores = 4;
            memory = 8192;
            disk = 250;
            mac = "BC:24:11:CA:51:3A";
          };
        };

        paper = incus "paper" {
          homelab.lanAddress = "192.168.1.155";
          homelab.guest = {
            host = "cube";
            memory = 8192;
            disk = 32;
            mac = "BC:24:11:2A:A7:BB";
          };
        };

        music = incus "music" {
          homelab.lanAddress = "192.168.1.156";
          homelab.guest = {
            host = "cube";
            cores = 2;
            memory = 2048;
            disk = 32;
            mounts."/mnt/media" = "/mnt/media";
          };
        };

        recipes = incus "recipes" {
          homelab.lanAddress = "192.168.1.157";
          homelab.guest = {
            host = "pve";
            disk = 16;
          };
        };

        home = incus "home" {
          homelab.lanAddress = "192.168.1.117";
          homelab.guest = {
            host = "pve";
            memory = 3072;
            disk = 32;
            mac = "BC:24:11:21:E0:4E";
            vlans = [
              {
                id = 20;
                mac = "BC:24:11:33:8D:CE";
                address = "192.168.20.117/24";
              }
            ];
          };
        };

        brain = incus "brain" {
          homelab.lanAddress = "192.168.1.243";
          homelab.guest = {
            host = "pve";
            cores = 4;
            memory = 8192;
            disk = 64;
            mac = "BC:24:11:D3:65:F1";
          };
        };

        auth = incus "auth" {
          homelab.lanAddress = "192.168.1.31";
          homelab.guest = {
            host = "pve";
            cores = 1;
            memory = 1024;
            mac = "BC:24:11:40:64:96";
          };
        };

        mirror = incus "mirror" {
          homelab.lanAddress = "192.168.1.159";
          homelab.guest = {
            host = "pve";
            mounts."/var/lib/mirror" = "/mnt/user/mirror";
          };
        };

        cache = incus "cache" {
          homelab.lanAddress = "192.168.1.160";
          homelab.guest = {
            host = "pve";
            pool = "nas-cache";
            disk = null;
          };
        };

        runner = incus "runner" {
          homelab.lanAddress = "192.168.1.161";
          homelab.guest = {
            host = "pve";
            cores = 8;
            memory = 32768;
            disk = 200;
            background = true;
          };
          deployment.tags = [ ];
        };

        code = incus "code" {
          homelab.lanAddress = "192.168.1.163";
          homelab.guest = {
            host = "pve";
            cores = 12;
            memory = 49152;
            disk = 200;
          };
        };

        pve = {
          imports = [ ./hosts/pve ];
          deployment.tags = [ ];
        };

        cube = {
          imports = [ ./hosts/cube ];
          deployment.tags = [ ];
        };
      };
    };

}
