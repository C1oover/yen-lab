{ yen, ... }: {
  yen = {
    external.mobile.use = [ yen.aspects.readNotes ];
    aspects.readNotes.resources.shares."notes/personal" = "ro";
  };
}
