# Keep diagnostics testable independently of tryEval's boolean result.
let
  resolve = import ../default.nix;
  provider = { app = "search"; body.offers."work/search" = 5000; };
  request = { app = "client"; body.needs = [ "work/search" ]; };
  repeated = port: protocol: {
    app = "search";
    body.offers."work/search" = { inherit port protocol; perNode = true; };
  };
  replica = repeated 5000 "tcp";
  need = spec: { app = "client"; body.needs = [ ({ service = "work/search"; } // spec) ]; };
  unavailable = spec: bad "unresolved service requested by client on main" {
    hosts = { main = [ (need spec) ]; other = [ replica ]; };
  };
  bad = message: facts: { inherit message; result = resolve facts; };
in {
  invalidHosts = bad "expected a set of hosts" { hosts = []; };
  invalidList = bad "expected a list of aspects on main" { hosts.main = {}; };
  missingBody = bad "expected a set at aspect:empty on main" {
    hosts.main = [ { app = "empty"; origin = "aspect:empty"; } ];
  };
  missingMachine = bad "invalid user scope on missing" {
    hosts.main = [];
    users.missing.lee = [];
  };
  invalidOrigin = bad "invalid aspect name or origin on main" {
    hosts.main = [ (provider // { origin = null; }) ];
  };
  duplicateVault = bad "duplicate vault store" {
    hosts.a = [ { app = "storage"; body = { site = "east"; vault.id = "store"; }; } ];
    hosts.b = [ { app = "other"; body = { site = "west"; vault.id = "store"; }; } ];
  };
  placement = bad "invalid guest placement for guest" {
    hosts.main = [];
    guests.guest = { on = "absent"; apps = []; };
  };
  missing = bad "unresolved service requested by client" { hosts.main = [ request ]; };
  ambiguous = bad "duplicate service work/search from" { hosts = { a = [ provider ]; b = [ provider ]; }; };
  mixed = bad "duplicate service work/search from" { hosts = { a = [ provider ]; b = [ replica ]; }; };
  sameNode = bad "duplicate provider of work/search on" {
    hosts.main = [ replica ((repeated 5001 "tcp") // { app = "other"; }) ];
  };
  protocols = bad "inconsistent protocols for work/search" {
    hosts = { a = [ replica ]; b = [ (repeated 5001 "udp") ]; };
  };
  implicit = bad "ambiguous service work/search for" {
    hosts = { a = [ replica ]; b = [ replica request ]; };
  };
  noLocal = unavailable { select = "local"; };
  noParent = unavailable { select = "parent"; };
  noNamed = unavailable { node = "absent"; };
  noCandidates = bad "unresolved service requested by client on main" {
    hosts.main = [ (need { select = "any"; }) ];
  };
  conflicting = bad "invalid service request at" {
    hosts.main = [ replica (need { node = "main"; select = "all"; }) ];
  };
  unknown = bad "invalid service request at" {
    hosts.main = [ replica (need { select = "closest"; }) ];
  };
  conflictingRequests = bad "duplicate request" {
    hosts.main = [ replica { app = "client"; body.needs = [ "work/search" { service = "work/search"; select = "all"; } ]; } ];
  };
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
