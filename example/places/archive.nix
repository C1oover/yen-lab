{ yen, ... }: {
  yen.host.archive.use = [ yen.aspects.archive-policy ];
  yen.aspects.archive-policy.resources = {
    site = "office";
    vault.id = "offsite";
  };
}
