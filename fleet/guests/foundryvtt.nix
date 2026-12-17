{ yen, ... }: {
  yen = {
    guest.foundryvtt = { on = yen.host.athena; use = [ yen.aspects.foundry ]; };
    aspects.foundry = {
      resources = {
        mesh.address = "10.88.0.4";
        state.worlds = "/var/lib/foundryvtt";
        offers."games/foundry" = { port = 30000; mesh = true; };
      };
      nixos = {
        microvm = { hypervisor = "cloud-hypervisor"; vcpu = 1; mem = 2048; vsock.cid = 40; };
        networking.firewall.allowedTCPPorts = [ 30000 ];
      };
    };
  };
}
