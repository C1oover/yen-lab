_: {
  yen.aspects = {
    administrator = {
      resources = {
        offers."admin/ssh" = { port = 22; mesh = true; perNode = true; };
        needs = [
          { service = "pi/ssh"; node = "pi"; mesh = true; }
          { service = "ha/ssh"; node = "home-assistant"; mesh = true; }
        ];
      };
      nixos = import ../admin-ssh.nix;
    };
    manageAthena.resources.needs = [ { service = "admin/ssh"; node = "athena"; mesh = true; } ];
    manageArtemis.resources.needs = [ { service = "admin/ssh"; node = "artemis"; mesh = true; } ];
  };
}
