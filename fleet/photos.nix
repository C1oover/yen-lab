_: {
  yen.aspects.photos = {
    resources = {
      offers."photos/library" = { port = 2283; mesh = true; };
      state = {
        dumps = {
          path = "/var/backup/postgresql";
          owner = "postgres";
          group = "postgres";
          backups = 1;
        };
        database = { path = "/var/lib/postgresql"; owner = "postgres"; group = "postgres"; };
        library = {
          path = "/var/lib/immich";
          owner = "immich";
          group = "immich";
          backups = 1;
        };
      };
    };
    nixos.services.postgresqlBackup = { enable = true; databases = [ "immich" ]; };
    nixos.services.immich = {
      enable = true;
      host = "0.0.0.0";
      port = 2283;
      openFirewall = false;
      mediaLocation = "/var/lib/immich";
    };
  };
}
