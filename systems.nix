# Synthetic hardware, offline bridge. No host routing, credentials or public ingress.
{ inputs, fleet }:
let
  inherit (inputs) nixpkgs resources;
  inherit (nixpkgs) lib;
  inherit (fleet.plan) nodes;
  system = "x86_64-linux";
  # Keep the underlay separate from the overlay, including during bootstrap.
  suffix = peer: lib.last (lib.splitString "." peer.address);
  underlay = peer: "192.168.77." + suffix peer;
  endpoint = peer: "/ip4/${underlay peer}/tcp/4100";
  tap = node: "tap-" + suffix node.mesh;
  mac = node: "02:00:00:11:22:" + lib.fixedWidthString 2 "0"
    (lib.toHexString (builtins.fromJSON (suffix node.mesh)));
  base = name: node: {
    networking.hosts = lib.mapAttrs' (_: peer: lib.nameValuePair peer.address [ peer.domain ])
      (node.mesh.peers or {});
    networking.hostName = name;
    services.openssh.hostKeys = [ { type = "ed25519"; path = "/persist/ssh/ssh_host_ed25519_key"; } ];
    system.stateVersion = "26.11";
    imports = lib.optional (node ? mesh) (import ./mesh.nix {
      inherit inputs name node;
      endpoints = lib.mapAttrs (_: endpoint) (lib.intersectAttrs nodes node.mesh.peers);
    });
  };
  guest = name: node:
    let
      volume = s: {
        image = "${s.key}.img";
        mountPoint = s.path;
        size = if s.key == "worlds" then 10240 else 4096;
      };
    in nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        serviceURL = contract:
          let edge = lib.findSingle (e: e.name == contract && e.requires.channel == "mesh")
            (throw "undeclared mesh dependency ${contract}") (throw "ambiguous mesh dependency ${contract}") node.outgoing;
          in "http://${node.mesh.peers.${edge.provider.node}.domain}.awl:${toString edge.port}";
      };
      modules = fleet.guestModules.${name} ++ [
        (inputs.micro + "/nixos-modules/microvm")
        (base name node)
        {
          microvm = {
            interfaces = [ { type = "tap"; id = tap node; mac = mac node; } ];
            volumes = map volume node.state ++ [
              { image = "enrollment.img"; mountPoint = "/persist"; size = 128; }
            ];
            storeOnDisk = true;
          };
          fileSystems."/persist".neededForBoot = true;
          networking.useDHCP = false;
          networking.useNetworkd = true;
          systemd.network.networks."10-lab" = {
            matchConfig.MACAddress = mac node;
            address = [ "${underlay node.mesh}/24" ];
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
          "/nix" = { device = "/dev/disk/by-label/LABSTORE"; fsType = "bcachefs"; neededForBoot = true; };
          "/boot" = { device = "/dev/disk/by-label/LABBOOT"; fsType = "vfat"; };
          "/persist" = { device = "/dev/disk/by-label/LABDATA"; fsType = "bcachefs"; neededForBoot = true; };
        };
        inherit (resources.lib.preservation { inherit node; users = config.users.users; }) preservation;
      })
    ] ++ lib.optionals (node.guests != []) [
      (inputs.micro + "/nixos-modules/host")
      {
        microvm = {
          stateDir = "/persist/microvms";
          host = { enable = true; installCommand = false; };
          vms = lib.genAttrs node.guests (n: { evaluatedConfig = guests.${n}; });
        };
        networking.networkmanager.unmanaged = [ "interface-name:tap-*" "interface-name:br-lab" ];
        systemd.network = {
          enable = true;
          netdevs."10-lab".netdevConfig = { Name = "br-lab"; Kind = "bridge"; };
          networks."10-lab" = {
            matchConfig.Name = "br-lab";
            address = [ "${underlay node.mesh}/24" ];
            networkConfig.ConfigureWithoutCarrier = true;
          };
          networks."11-taps" = {
            matchConfig.Name = map (n: tap nodes.${n}) node.guests;
            networkConfig.Bridge = "br-lab";
          };
        };
      }
    ];
  };
in guests // lib.mapAttrs host (lib.filterAttrs (_: n: n.parent == null) nodes)
