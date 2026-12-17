{ yen, ... }: {
  yen = {
    guest.cfingress = { on = yen.host.athena; use = [ yen.aspects.ingress ]; };
    aspects.ingress = {
      resources = {
        mesh.address = "10.88.0.5";
        needs = [ { service = "games/foundry"; node = "foundryvtt"; mesh = true; } ];
      };
      nixos.microvm = { hypervisor = "cloud-hypervisor"; vcpu = 1; mem = 512; vsock.cid = 20; };
    };
  };
}
