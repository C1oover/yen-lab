{ yen, ... }: {
  yen = {
    user.writer.use = [ yen.aspects.workspace ];
    aspects.workspace.use = [ yen.aspects.fish yen.aspects.editor yen.aspects.notes ];
  };
}
