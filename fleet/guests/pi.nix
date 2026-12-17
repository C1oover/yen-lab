{ yen, ... }: {
  yen = {
    guest.pi = { on = yen.host.athena; use = [ yen.aspects.agent ]; };
    aspects.agent = {
      resources = {
        mesh.address = "10.88.0.3";
        state.data = "/var/lib/pi";
        state.inbox = { path = "/srv/inbox"; owner = "pi"; group = "users"; };
        offers."pi/ssh" = { port = 22; mesh = true; };
        needs = [
          { service = "inference/strata"; select = "parent"; mesh = true; }
          { service = "inference/embeddings"; select = "parent"; mesh = true; }
        ];
      };
      nixos = { pkgs, serviceURL, ... }: {
        age.secrets.strata = {
          file = "/persist/enrollment/strata.age";
          owner = "pi";
          mode = "0400";
        };
        users.users.pi = {
          isNormalUser = true;
          home = "/var/lib/pi";
          packages = with pkgs; [ pi-coding-agent tmux git ripgrep ];
        };
        environment.etc."pi/models.json".text = builtins.toJSON {
          providers.strata = {
            baseUrl = serviceURL "inference/strata" + "/v1";
            api = "openai-completions";
            apiKey = "!cat /run/agenix/strata";
            models = [ { id = "athena"; name = "Athena"; } ];
          };
        };
        environment.variables.EMBEDDINGS_URL = serviceURL "inference/embeddings" + "/v1";
        systemd.tmpfiles.rules = [
          "d /srv/inbox 0700 pi users -"
          "d /var/lib/pi 0700 pi users -"
          "d /var/lib/pi/.pi/agent 0700 pi users -"
          "L /var/lib/pi/.pi/agent/models.json - - - - /etc/pi/models.json"
        ];
        microvm = { hypervisor = "cloud-hypervisor"; vcpu = 4; mem = 6144; vsock.cid = 50; };
        services.openssh = { enable = true; openFirewall = false; };
      };
    };
  };
}
