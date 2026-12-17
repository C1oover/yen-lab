{ resources, node, rows }:
{ pkgs, lib, ... }:
let
  peers = lib.mapAttrs (name: peer: {
    idFile = "/persist/enrollment/sync/${name}";
    address = "tcp://${peer.domain}.awl:22000";
  }) node.mesh.peers;
in resources.lib.experimental.syncthing {
  inherit node rows peers;
  user = "cloover";
  group = "users";
  home = "/home/cloover/.local/state/syncthing";
  # Only the node offering this service accepts connections from the overlay.
  listen = if builtins.any (offer: offer.name == "sync/vault") node.offers
    then "tcp://${node.mesh.address}:22000" else "tcp://127.0.0.1:22000";
} { inherit pkgs lib; }
