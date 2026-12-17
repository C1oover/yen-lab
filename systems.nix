# Synthetic hardware, offline bridge. No host routing, credentials or public ingress.
{ inputs, fleet }:
let
  inherit (inputs) nixpkgs resources;
  inherit (nixpkgs) lib;
  inherit (fleet.plan) nodes;
  system = "x86_64-linux";
  # Keep the underlay separate from the overlay, including during bootstrap.
  underlay = node: lib.replaceStrings [ "10.88." ] [ "192.168." ] node.mesh.address;
  endpoint = peer: "/ip4/${underlay { mesh = peer; }}/tcp/4100";
  base = name: node: {
    networking.hostName = name;
    system.stateVersion = "26.11";
    imports = lib.optional (node ? mesh) (import ./mesh.nix {
      inherit inputs name node;
      endpoints = lib.mapAttrs (_: endpoint) node.mesh.peers;
    });
  };
  guest = name: node:
    let
      suffix = builtins.substring 0 2 (builtins.hashString "sha256" name);
      volume = s: {
        image = "${s.key}.img";
        mountPoint = s.path;
        size = if s.key == "worlds" then 10240 else 4096;
      };
    in nixpkgs.lib.nixosSystem {
      inherit system;
      modules = fleet.guestModules.${name} ++ [
        (inputs.micro + "/nixos-modules/microvm")
        (base name node)
        {
          microvm = {
            interfaces = [ { type = "tap"; id = "tap-${suffix}"; mac = "02:00:00:11:22:${suffix}"; } ];
            volumes = map volume node.state ++ [
              { image = "enrollment.img"; mountPoint = "/persist"; size = 128; }
            ];
            storeOnDisk = true;
          };
          fileSystems."/persist".neededForBoot = true;
          networking.useDHCP = false;
          networking.useNetworkd = true;
          systemd.network.networks."10-lab" = {
            matchConfig.MACAddress = "02:00:00:11:22:${suffix}";
            address = [ "${underlay node}/24" ];
          };
        }
      ];
    };
  guests = lib.mapAttrs guest (lib.filterAttrs (_: n: n.parent != null) nodes);
  host = name: node: nixpkgs.lib.nixosSystem {
    inherit system;
    modules = fleet.modules.${name} ++ [
      (base name node)
      inputs.preservation.nixosModules.default
      ({ config, ... }: {
        boot.loader.systemd-boot.enable = true;
        fileSystems = {
          "/" = { device = "tmpfs"; fsType = "tmpfs"; };
          "/boot" = { device = "/dev/disk/by-label/LABBOOT"; fsType = "vfat"; };
          "/persist" = { device = "/dev/disk/by-label/LABDATA"; fsType = "bcachefs"; neededForBoot = true; };
        };
        inherit (resources.lib.preservation { inherit node; users = config.users.users; }) preservation;
      })
    ] ++ lib.optionals (node.guests != []) [
      (inputs.micro + "/nixos-modules/host")
      {
        microvm.host = { enable = true; installCommand = false; };
        microvm.vms = lib.genAttrs node.guests (n: { evaluatedConfig = guests.${n}; });
        networking.networkmanager.unmanaged = [ "interface-name:tap-*" "interface-name:br-lab" ];
        systemd.network = {
          enable = true;
          netdevs."10-lab".netdevConfig = { Name = "br-lab"; Kind = "bridge"; };
          networks."10-lab" = {
            matchConfig.Name = "br-lab";
            address = [ "${underlay node}/24" ];
            networkConfig.ConfigureWithoutCarrier = true;
          };
          networks."11-taps" = {
            matchConfig.Name = map (n: "tap-${builtins.substring 0 2 (builtins.hashString "sha256" n)}") node.guests;
            networkConfig.Bridge = "br-lab";
          };
        };
      }
    ];
  };
in guests // lib.mapAttrs host (lib.filterAttrs (_: n: n.parent == null) nodes)
