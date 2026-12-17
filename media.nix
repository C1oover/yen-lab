# Optional guest, deliberately outside the automatically imported fleet.
{ yen, ... }:
let
  tcp = [ 5055 6767 7878 8096 8989 8686 6969 8084 9091 9696 8191 ];
  udp = [ 7359 1900 ];
  offer = protocol: port: {
    name = "media/${protocol}-${toString port}";
    value = { inherit protocol port; mesh = true; };
  };
  offers = builtins.listToAttrs ((map (offer "tcp") tcp) ++ (map (offer "udp") udp));
in {
  yen = {
    guest.nixarr = { on = yen.host.athena; use = [ yen.aspects.media ]; };
    aspects.media = {
      resources = {
        inherit offers;
        mesh.address = "10.88.0.7";
        state.library = "/data";
      };
      nixos.microvm = { hypervisor = "cloud-hypervisor"; mem = 8192; vcpu = 4; vsock.cid = 30; };
    };
    aspects.media-client = {
      at = yen.host.athena;
      resources.needs = map (service: { inherit service; node = "nixarr"; mesh = true; }) (builtins.attrNames offers);
    };
  };
}
