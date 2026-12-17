let
  resolve = import ../default.nix;
  project = import ../adapters/preservation.nix;
  users = {
    root = { home = "/root"; group = "root"; };
    alice = { home = "/people/alice"; group = "team"; };
    bob = { home = "/people/alice"; group = "other"; };
  };
  example = { home ? "granular", root ? "reset", system ? {}, extra ? {}, durableHomes ? [] }:
    project {
      inherit users durableHomes;
      node = (resolve {
        hosts.test = [ { app = "host"; body = { inherit root; state = system; }; } ];
        users.test = extra // {
          alice = [ { app = "notes"; body = {
            inherit home;
            state = {
              data = "notes";
              profile = { path = ".prefs"; kind = "file"; };
            };
          }; } ];
        };
      }).nodes.test;
    };
  rejects = options: !(builtins.tryEval (builtins.deepSeq (example options) true)).success;
  binds = options: (example options).preservation.preserveAt."/persist";
  alice = (binds {}).users.alice;
  dir = builtins.head alice.directories;
  whole = { home = "whole"; };
in {
  effectiveHome = alice.home == "/people/alice" && dir.directory == "notes" && dir.group == "team";
  fileBind = (builtins.head alice.files).mode == "0600";
  noDuplicateBind = (binds {}).directories == [] && (binds {}).files == [] && (binds whole).users == {};
  persistent = !(example { root = "persistent"; }).preservation.enable;
  whole = builtins.length (example whole).rows == 2 && (binds whole).files == [] &&
    (builtins.head (binds whole).directories).directory == "/people/alice";
  nativeRequiresBacking = rejects { home = "native"; };
  nativeVerified = !(example { home = "native"; durableHomes = [ "/people/alice" ]; }).preservation.enable;
  overlapScopes = rejects { system.conflict = "/people/alice/notes"; };
  overlapParent = rejects { system.conflict = "/people/alice"; };
  overlapWhole = rejects (whole // { system.conflict = "/people/alice/other"; });
  overlapAccounts = rejects { extra.bob = [ { app = "other"; body.state.data = "notes/sub"; } ]; };
  backingLoop = rejects { system.loop = "/persist/path"; };
  unsafeSpecifier = rejects { system.bad = "/var/%u"; };
}
