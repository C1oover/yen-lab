{ yen, ... }: {
  yen = {
    guest.cfingress = { on = yen.host.athena; use = [ yen.aspects.ingress ]; };
    aspects.ingress = {
      resources = {
        mesh.address = "10.88.0.5";
        needs = [ { service = "games/foundry"; node = "foundryvtt"; mesh = true; } ];
      };
      nixos = { lib, config, serviceURL, ... }: let
        id = "00000000-0000-4000-8000-000000000001";
      in {
        microvm = { hypervisor = "cloud-hypervisor"; vcpu = 1; mem = 512; vsock.cid = 20; };
        age.secrets.ingress = { file = "/persist/enrollment/ingress.age"; mode = "0400"; };
        services.cloudflared = {
          enable = true;
          tunnels.${id} = {
            credentialsFile = config.age.secrets.ingress.path;
            ingress."games.example.invalid" = serviceURL "games/foundry";
            default = "http_status:404";
          };
        };
        # Never connect a lab instance to a public tunnel.
        systemd.services."cloudflared-tunnel-${id}".wantedBy = lib.mkForce [];
      };
    };
  };
}
