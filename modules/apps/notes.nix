_: {
  yen.aspects.notes.resources.state = {
    identity = { path = ".local/state/notes-sync"; class = "local"; };
    vault = {
      path = "vault";
      dataset = "notes/personal";
      backups = 1;
      sync = "rw";
    };
  };
}
