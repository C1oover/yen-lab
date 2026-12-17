{ yen, ... }: {
  yen = {
    host.artemis = { users = [ yen.user.cloover ]; use = with yen.aspects; [ desktop tablet administrator ]; };
    aspects.administrator.resources = {
      mesh.address = "10.88.0.2";
      needs = [
        { service = "admin/ssh"; node = "athena"; mesh = true; }
        { service = "sync/vault"; node = "athena"; mesh = true; }
      ];
    };
    aspects.tablet.nixos = {
      boot.loader.systemd-boot.enable = true;
      hardware.graphics.enable = true;
      powerManagement.enable = true;
      services.libinput.enable = true;
      environment.etc."niri/outputs.kdl".text = ''
        output "Unknown-1" { mode "2560x1600@59.99"; scale 1.5; }
      '';
    };
  };
}
