{ pkgs, yen, std }:
let
  # Feed the same NixOS modules to the test driver as to a normal host target.
  fleet = yen.mkFlake { inherit std; } [
    (import ../example/_builders.nix)
    ({ yen, ... }: {
      yen.aspects.test-nodes = {
        at = yen.kinds.host;
        out = { host, sinks, ... }: { testNodes.${host.name}.imports = sinks.nixos; };
      };
    })
  ];
in
assert fleet.yen.ok;
pkgs.testers.runNixOSTest {
  name = "yen-builders";
  defaults = {
    nix.enable = true;
    nix.settings.substitute = false;
    virtualisation.writableStore = true;
  };
  nodes = {
    builder = {
      inherit (fleet.testNodes.builder) imports;
      services.openssh = {
        enable = true;
        settings = { KbdInteractiveAuthentication = false; PasswordAuthentication = false; PermitRootLogin = "no"; };
        authorizedKeysFiles = [ "/run/authorized/%u" ];
      };
    };
    client = {
      inherit (fleet.testNodes.client) imports;
      nix.settings.max-jobs = 0;
      environment.etc."payload.nix".text = ''
        builtins.derivation {
          name = "speaker-payload";
          system = builtins.currentSystem;
          builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
          args = [ "-c" "echo playback > $out" ];
        }
      '';
    };
  };
  testScript = ''
    import shlex
    from datetime import timedelta
    start_all()
    builder.wait_for_unit("sshd.service")
    client.wait_for_unit("multi-user.target")

    # The driver transfers only public keys over the separate test console.
    client.succeed("mkdir -p -m700 /root/.ssh /run/keys; ssh-keygen -q -t ed25519 -N \"\" -f /run/keys/builder")
    public = client.succeed("cat /run/keys/builder.pub").strip()
    host = builder.succeed("cat /etc/ssh/ssh_host_ed25519_key.pub").strip()
    forced = 'restrict,command="/run/current-system/sw/bin/nix-daemon --stdio" '
    client.succeed("echo " + shlex.quote("builder " + host) + " > /root/.ssh/known_hosts")
    client.succeed("echo StrictHostKeyChecking=yes > /root/.ssh/config")

    build = "nix-build --no-out-link /etc/payload.nix"
    client.fail(build, timeout=timedelta(seconds=30))
    builder.succeed("mkdir -p /run/authorized; echo " + shlex.quote(forced + public) + " > /run/authorized/nixbuild")
    out = client.succeed(build, timeout=timedelta(seconds=90)).strip()
    assert out.startswith("/nix/store/") and out.endswith("-speaker-payload"), out
    for guest in (builder, client):
        guest.succeed(f"nix-store --check-validity {out} && grep -Fx playback {out}")
  '';
}
