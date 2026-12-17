{ yen, ... }: {
  yen = {
    host.artemis = { users = [ yen.user.cloover ]; use = with yen.aspects; [ desktop tablet ]; };
    aspects.tablet.nixos = {
      hardware.graphics.enable = true;
      powerManagement.enable = true;
      services.libinput.enable = true;
      environment.etc."niri/outputs.kdl".text = ''
        output "Unknown-1" { mode "2560x1600@59.99"; scale 1.5; }
      '';
    };
  };
}
