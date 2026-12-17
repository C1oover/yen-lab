{ yen, ... }: {
  yen = {
    host.athena = {
      users = [ yen.user.cloover ];
      use = with yen.aspects; [ desktop workstation strata embeddings controls photos haClient ];
    };
    aspects = {
      workstation = {
        resources = {
          mesh.address = "10.88.0.1";
          offers."sync/vault" = { port = 22000; mesh = true; };
          offers."admin/ssh" = { port = 22; mesh = true; };
          vault = { id = "cloud"; externalSite = "offsite"; };
        };
        nixos = {
          boot.loader.systemd-boot.enable = true;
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
      embeddings = let port = 8081; model = "/persist/models/WeMM-Embedding-2B-Q4_K_M.gguf"; in {
        resources.offers."inference/embeddings" = { inherit port; mesh = true; };
        nixos = {
          services.llama-cpp = {
            enable = true;
            openFirewall = false;
            settings = { inherit model port; host = "0.0.0.0"; embedding = true; };
          };
          systemd.services.llama-cpp.unitConfig.ConditionPathExists = model;
        };
      };
      controls.resources.needs = [
        { service = "pi/ssh"; node = "pi"; mesh = true; }
        { service = "games/foundry"; node = "foundryvtt"; mesh = true; }
        { service = "ha/ssh"; node = "home-assistant"; mesh = true; }
      ];
    };
  };
}
