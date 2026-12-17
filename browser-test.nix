{ pkgs }:
let
  helium = import ./packages/helium.nix { inherit pkgs; };
  page = pkgs.writeTextDir "index.html" ''
    <script>
      const id = location.search.slice(1);
      const old = localStorage.getItem('isolation');
      const cookie = document.cookie;
      document.cookie = 'space=' + id + ';path=/';
      localStorage.setItem('isolation', id);
      fetch('/seen/' + id + '/' + old + '/' + encodeURIComponent(cookie) + '/end');
    </script>
  '';
in pkgs.testers.runNixOSTest {
  name = "helium-spaces";
  nodes.client = {
    users.users.tester.isNormalUser = true;
    virtualisation = { memorySize = 4096; cores = 3; vlans = []; };
    networking.firewall.extraCommands = "iptables -A OUTPUT ! -o lo -m owner --uid-owner tester -j REJECT; ip6tables -A OUTPUT ! -o lo -m owner --uid-owner tester -j REJECT";
    fonts.packages = [ pkgs.dejavu_fonts ];
    environment.systemPackages = [ helium pkgs.xvfb-run pkgs.xauth pkgs.dbus ];
    systemd.services.page = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        DynamicUser = true;
        ExecStart = "${pkgs.python3}/bin/python3 -m http.server 8080 --bind 127.0.0.1 --directory ${page}";
      };
    };
  };
  testScript = ''
    client.start()
    client.wait_for_unit("multi-user.target")
    client.wait_for_open_port(8080)
    client.fail("runuser -u tester -- helium --space=../../bad")
    client.fail("runuser -u tester -- helium --no-sandbox")
    def visit(space: str, tag: str, expected: str) -> None:
        client.succeed(f"systemd-run --unit=web{tag} --uid=tester --setenv=HOME=/home/tester --setenv=PATH=/run/current-system/sw/bin /run/current-system/sw/bin/xvfb-run -a dbus-run-session -- helium --space={space} http://127.0.0.1:8080/?{tag}")
        client.wait_until_succeeds(f"journalctl -u page -o cat | grep -F '/seen/{tag}/{expected}/end'", timeout=50)
    visit("01", "first", "null/")
    visit("01", "again", "first/space%3Dfirst")
    visit("02", "second", "null/")
    visit("admin", "privileged", "null/")
    for name in ("01", "02", "admin"):
        client.succeed(f"test $(stat -c %a /home/tester/.local/share/helium/{name}) = 700")
    client.succeed("systemctl stop webfirst websecond webprivileged")
    client.shutdown()
  '';
}
