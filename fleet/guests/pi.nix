{ yen, ... }: {
  yen = {
    guest.pi = { on = yen.host.athena; use = [ yen.aspects.agent ]; };
    aspects.agent = {
      resources = {
        mesh.address = "10.88.0.3";
        state.data = "/var/lib/pi";
        offers."pi/ssh" = { port = 22; mesh = true; };
        needs = [
          { service = "inference/strata"; select = "parent"; mesh = true; }
          { service = "inference/embeddings"; select = "parent"; mesh = true; }
        ];
      };
      nixos = {
        microvm = { hypervisor = "cloud-hypervisor"; vcpu = 4; mem = 6144; vsock.cid = 50; };
        services.openssh = { enable = true; openFirewall = false; };
      };
    };
  };
}
