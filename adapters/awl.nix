# Explicit node-level compatibility transport. Never consumes application/PQ edges.
{ node, name, awl, identity, pinDir, endpoints ? {}, bootstrap ? [],
  interface ? "awl0", prefix ? 24, listen ? [ "/ip4/0.0.0.0/tcp/4100" ],
  reconnect ? 5, public ? [], defaultBootstrap ? false,
  dns ? false, socks5 ? false }:
{ pkgs, lib, config, ... }:
let
  inherit (node) mesh;
  policy = pkgs.writeText "awl-public-policy.json" (builtins.toJSON {
    inherit mesh name identity pinDir endpoints bootstrap interface prefix listen reconnect defaultBootstrap dns socks5;
  });
  offers = builtins.filter (p: p.mesh or false) node.offers;
  flows = builtins.filter (e: e.requires.channel == "mesh") node.incoming;
  range = from: to: toString from + lib.optionalString (from != to) "-${toString to}";
  port = p: "${p.protocol} dport ${range p.port p.endPort}";
  allow = src: service: ''iifname "${interface}" ip saddr ${src} ip daddr ${mesh.address} ${service} accept'';
  rules = lib.unique (
    (map (e: allow mesh.peers.${e.consumer.node}.address (port e)) flows) ++
    lib.concatMap (p: lib.concatMap (proto:
      map (r: allow p.address "${proto} dport ${range r.from r.to}") mesh.${proto})
      [ "tcp" "udp" ]) (builtins.attrValues mesh.peers)
  );
  accepts = lib.concatStringsSep "\n" rules;
  global = lib.concatMap (proto: map (r: "${proto} dport ${range r.from r.to} drop") mesh.${proto})
    [ "tcp" "udp" ];
  private = builtins.filter (p: !(builtins.elem p.name public)) offers;
in {
  imports = [ awl.nixosModules.default ];
  assertions = [
    { assertion = builtins.match "[A-Za-z0-9_-]{1,15}" interface != null &&
        builtins.isBool defaultBootstrap && builtins.isBool dns && builtins.isBool socks5 &&
        builtins.isInt prefix && prefix >= 1 && prefix <= 30 &&
        builtins.match "[a-z0-9][a-z0-9-]*" name != null &&
        builtins.all (n: mesh.peers ? ${n}) (builtins.attrNames endpoints) &&
        interface != "lo" && config.networking.firewall.enable &&
        builtins.all (n: builtins.elem n (map (o: o.name) offers)) public;
      message = "AWL requires a dedicated interface, active firewall and valid public exceptions."; }
    { assertion = builtins.all (p: builtins.isString p && !builtins.hasContext p &&
        lib.hasPrefix "/" p && !lib.hasPrefix "/nix/store/" p) [ identity pinDir ];
      message = "AWL enrollment requires absolute runtime paths."; }
  ];
  boot.kernelModules = [ "tun" ];
  services.awl = {
    enable = true;
    package = awl.packages.${pkgs.stdenv.hostPlatform.system}.default;
    dataDir = "/run/awl";
    interfaceName = interface;
    extraPackages = [ pkgs.iproute2 ];
  };
  systemd.services.awl = {
    after = [ "nftables.service" ];
    requires = [ "nftables.service" ];
    preStart = lib.mkAfter ''
      umask 077
      ${pkgs.python3}/bin/python3 ${./awl.py} ${policy}
    '';
  };
  networking = {
    hosts = lib.mapAttrs' (_: p: lib.nameValuePair p.address [ "${p.domain}.awl" ]) mesh.peers;
    firewall.extraInputRules = accepts;
    nftables.enable = true;
    # A global NixOS allow rule cannot bypass receiver policy. Recheck even
    # established inbound connections when the policy changes.
    nftables.tables.yen-mesh = {
      family = "inet";
      content = ''
        chain input {
          type filter hook input priority -10; policy accept;
          iifname "lo" accept
          ct direction reply ct state established,related accept
          ${accepts}
          iifname "${interface}" drop
          ${lib.concatStringsSep "\n" global}
          ${lib.concatMapStringsSep "\n" (p: "${port p} drop") private}
        }
        chain forward {
          type filter hook forward priority -10; policy accept;
          iifname "${interface}" drop
          oifname "${interface}" drop
        }
        chain output {
          type filter hook output priority -10; policy accept;
          ip daddr 127.0.0.1 tcp dport 8639 meta skuid != 0 reject
          ${lib.optionalString socks5 "ip daddr 127.0.0.1 tcp dport 8080 meta skuid != 0 reject"}
        }
      '';
    };
  };
}
