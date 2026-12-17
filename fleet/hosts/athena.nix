{ yen, ... }: {
  yen = {
    host.athena = {
      users = [ yen.user.cloover ];
      use = with yen.aspects; [ desktop workstation strata embeddings controls ];
    };
    aspects = {
      workstation = {
        resources.mesh = { address = "10.88.0.1"; tcp = [ 22 ]; };
        nixos = {
          services.xserver.videoDrivers = [ "nvidia" ];
          hardware.nvidia.open = true;
          programs.coolercontrol.enable = true;
          services.openssh = { enable = true; openFirewall = false; };
          environment.etc."niri/outputs.kdl".text = ''
            output "DP-1" { mode "2560x1440@164.999"; variable-refresh-rate; }
            output "HDMI-A-1" { mode "3840x2160@60"; position x=2560 y=-360; }
          '';
        };
      };
      strata.resources.offers."inference/strata" = { port = 5000; mesh = true; };
      embeddings.resources.offers."inference/embeddings" = { port = 8081; mesh = true; };
      controls.resources.needs = [
        { service = "pi/ssh"; node = "pi"; mesh = true; }
        { service = "games/foundry"; node = "foundryvtt"; mesh = true; }
        { service = "ha/ssh"; node = "home-assistant"; mesh = true; }
        { service = "ha/ui"; node = "home-assistant"; mesh = true; }
      ];
    };
  };
}
