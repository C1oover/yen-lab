{ yen, ... }: {
  yen = {
    guest.home-assistant = { on = yen.host.athena; use = [ yen.aspects.automation ]; };
    aspects.automation = {
      resources = {
        mesh.address = "10.88.0.6";
        state = { config = "/var/lib/hass"; matter = "/var/lib/private/matterjs-server"; thread = "/var/lib/thread"; };
        offers = {
          "ha/ssh" = { port = 22; mesh = true; };
          "ha/ui" = { port = 8123; mesh = true; };
        };
      };
      nixos = {
        microvm = { hypervisor = "qemu"; vcpu = 4; mem = 4096; };
        services.openssh = { enable = true; openFirewall = false; };
        services.home-assistant = {
          enable = true;
          config.default_config = {};
          extraComponents = [ "matter" "thread" ];
        };
      };
    };
  };
}
