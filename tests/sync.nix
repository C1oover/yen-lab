let
  resolve = import ../default.nix;
  dataset = "notes/shared";
  row = { path = "/srv/notes"; inherit dataset; };
  app = data: { app = "notes"; body.state.data = row // data; };
  hosts.box = [ (app { sync = "rw"; }) ];
  external.phone = [ { app = "mobile"; body.shares.${dataset} = "ro"; } ];
  plan = resolve { inherit hosts external; };
  rejects = facts: !(builtins.tryEval (builtins.deepSeq (resolve facts) true)).success;
in {
  explicitReader = (builtins.head plan.nodes.box.sync).peers == [ { node = "phone"; mode = "ro"; } ];
  noRemotePath = !(builtins.head plan.external.phone.sync ? path) &&
    (builtins.head plan.external.phone.sync).stateId == null;
  noImplicitShare = (resolve { hosts.box = [ (app {}) ]; }).nodes.box.sync == [];
  noImplicitBackup = plan.nodes.box.backups == [];
  duplicateEndpoint = rejects { inherit hosts; external.box = []; };
  noExternalSystem = rejects { inherit hosts; external.mobile = [ (app { sync = "rw"; }) ]; };
  noLocalSync = rejects { inherit external; hosts.box = [ (app { class = "local"; sync = "rw"; }) ]; };
  noSelfShare = rejects { inherit hosts; };
  noReadersOnly = rejects { inherit external; hosts.box = [ (app { sync = "ro"; }) ]; };
  noDualRoots = rejects { inherit external; hosts.box = [
    (app { sync = "rw"; })
    { app = "duplicate"; body.state.other = row // { path = "/srv/other"; sync = "ro"; }; }
  ]; };
}
