{ yen, ... }: {
  yen = {
    host.desk = {
      users = [ yen.user.writer ];
      use = [ yen.aspects.machine ];
    };
    aspects.machine = {
      resources = {
        site = "lab";
        root = "reset";
        vault = { id = "archive"; externalSite = "offsite"; };
      };
      nixos.users.users.writer = { isNormalUser = true; uid = 1100; };
    };
  };
}
