{ yen, ... }: {
  # An external offer bound locally to its uploader. No synthetic cloud host.
  yen.aspects.remote = {
    at = yen.host.studio;
    resources.vault = {
      id = "object-store";
      externalSite = "provider-a";
    };
  };
}
