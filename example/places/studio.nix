{ yen, ... }: {
  yen.host.studio = {
    users = [ yen.user.writer ];
    use = [ yen.aspects.studio-policy yen.aspects.search ];
  };
  yen.aspects.studio-policy.resources = {
    site = "home";
    root = "reset";
  };
  yen.aspects.studio-papers = {
    at = yen.at.all [ yen.user.writer (yen.at.parent yen.host.studio) ];
    resources.state.documents = import ../people/_papers.nix "Documents" // {
      backups = 2;
      performance = { write = "fast"; rest = "capacity"; };
      redundancy.parity = 1;
    };
  };
  yen.guest.worker = {
    on = yen.host.studio;
    use = [ yen.aspects.reader ];
  };
}
