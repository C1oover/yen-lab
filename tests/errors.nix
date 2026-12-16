# Keep diagnostics testable independently of tryEval's boolean result.
let
  resolve = import ../default.nix;
  provider = { app = "search"; body.offers."work/search" = 5000; };
  request = { app = "client"; body.needs = [ "work/search" ]; };
  bad = message: facts: { inherit message; result = resolve facts; };
in {
  placement = bad "invalid guest placement for guest" {
    hosts.main = [];
    guests.guest = { on = "absent"; apps = []; };
  };
  missing = bad "unresolved service requested by client" { hosts.main = [ request ]; };
  ambiguous = bad "duplicate service work/search" { hosts = { a = [ provider ]; b = [ provider ]; }; };
  request = bad "duplicate request" {
    hosts.main = [ provider { app = "reader"; body.needs = request.body.needs ++ request.body.needs; } ];
  };
  collision = bad "overlapping state" {
    hosts.main = [ { app = "writer"; body.state = { a = "/srv/x"; b = "/srv/x"; }; } ];
  };
  shortfall = bad "insufficient independent sites" {
    hosts.main = [ { app = "writer"; body = { site = "lab"; state.files = { path = "/srv"; backups = 1; }; }; } ];
  };
}
