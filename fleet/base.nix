{ yen, ... }: {
  imports = [ ../modules/base.nix ../modules/apps/editor.nix ];
  yen.aspects.guestConfig = {
    at = yen.kinds.guest;
    out = { guest, sinks, ... }: { guestModules.${guest.name} = sinks.nixos; };
  };
}
