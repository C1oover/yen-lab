let
  resolve = import ../default.nix;
  inherit (builtins) all deepSeq filter head length tryEval;
  rejects = facts: !(tryEval (deepSeq (resolve facts) true)).success;
  # Synthetic facts test the adapter boundary. The deployed example is separate.
  claim = app: body: { inherit app body; };
  home = claim "policy" { site = "home"; root = "reset"; };
  api = claim "search" { offers."work/search" = 5000; };
  reader = claim "reader" { needs = [ "work/search" ]; };
  store = id: site: claim "store" { inherit site; vault = { inherit id; }; };
  cloud = claim "remote" { vault = { id = "remote"; externalSite = "cloud"; }; };
  settings = claim "editor" { state.settings = ".config/zed"; };
  docs = claim "papers" {
    state.docs = {
      path = "Documents";
      dataset = "writer/papers";
      backups = 2;
      redundancy.parity = 1;
      performance.write = "fast";
    };
  };
  whole = claim "whole" { home = "whole"; };
  worker = { on = "main"; apps = [ reader ]; };
  data = {
    hosts.main = [ home api cloud ];
    hosts.offsite = [ (store "nas" "office") ];
    guests.worker = worker;
    users.main.writer = [ settings docs whole ];
  };
  plan = resolve data;
  main = plan.nodes.main;
  guest = plan.nodes.worker;
  find = key: rows: head (filter (s: s.key == key) rows);
  document = find "docs" main.state;
  withUser = apps: { hosts.main = [ home ]; users.main.writer = apps; };
  withSystem = apps: { hosts.main = apps; };
  badPath = path: rejects (withUser [ (claim "bad" { state.x = path; }) ]);
  results = (import ./mesh.nix) // (import ./sync.nix) // (import ./services.nix) // (import ./placement.nix) // (import ./preservation.nix) // builtins.mapAttrs (_: case: !(tryEval (deepSeq case.result true)).success) (import ./errors.nix) // {
    origin = (head guest.outgoing).requestedBy == "reader" &&
      (head guest.outgoing).offeredBy == "search" && (head main.backups).requestedBy == "papers";
    noImplicitIsolation = !(head guest.outgoing ? enforcement);
    rejectLegacyScope = rejects (data // { workloads = {}; });
    revokeBoth = let revoked = (resolve (data // { guests.worker = worker // { apps = []; }; })).nodes;
      in revoked.main.incoming == [] && revoked.worker.outgoing == [] && revoked.worker.parent == "main";
    scopedPlans = main.backups != [] && plan.nodes.offsite.state == [] && plan.nodes.offsite.backups == [] && guest.state == [];
    parentInferred = guest.parent == "main" && main.guests == [ "worker" ];
    noAmbientGrants = guest.incoming == [] && main.outgoing == [] &&
      (resolve (withSystem [ api ])).nodes.main.incoming == [];
    oneRequestBothEnds = length main.incoming == 1 && main.incoming == guest.outgoing &&
      (head main.incoming).consumer.app == "reader" && (head main.incoming).port == 5000;
    removeRequest = (resolve (data // {
      guests.worker = worker // { apps = []; };
    })).nodes.main.incoming == [];
    wholeRetainsFacts = length main.state == 2 && document.placement == "home" &&
      document.redundancy.parity == 1 && document.performance.write == "fast";
    inferUser = document.owner == "writer" && document.mode == "0700";
    privateDefault = (find "settings" main.state).class == "private" &&
      (find "settings" main.state).backups == 0;
    serviceOwner = let p = resolve (withSystem [ (claim "daemon" {
      runAs = "agent"; state.key = { path = "/srv/key"; kind = "file"; };
    }) ]); s = head p.nodes.main.state;
      in s.owner == "agent" && s.mode == "0600" && s.placement == "native";
    separateDurableHome = let
      p = resolve (withUser [ settings (claim "policy" { home = "native"; }) ]);
    in (head p.nodes.main.state).placement == "native";
    granular = (head (resolve (withUser [ settings ])).nodes.main.state).placement == "bind";
    encryptedPlans = length main.backups == 2 && all
      (j: j.protection == "source-encrypted" && j.status == "planned") main.backups;
    externalWithoutNode = length (filter (j: j.destination.receiver == null) main.backups) == 1;
    stableOrder = plan == resolve (data // {
      hosts = data.hosts // { main = [ cloud api home ]; };
      users.main.writer = [ whole docs settings ];
    });
    datasetIsNotPermission = let
      bind = import ../example/people/_papers.nix;
      a = claim "papers" { state.docs = bind "Documents"; };
      b = claim "papers" { state.docs = bind "/srv/papers"; };
      n = (resolve { hosts.a = []; hosts.b = [ b ]; users.a.writer = [ a ]; }).nodes;
    in (head n.a.state).dataset == (head n.b.state).dataset &&
      (head n.a.state).id != (head n.b.state).id &&
      n.a.outgoing == [] && n.b.incoming == [] && n.a.backups == [];
    requireDistinctSites = rejects (data // {
      hosts = data.hosts // { offsite = [ (store "nas" "cloud") ]; };
    });
    externalScopedToUploader = rejects (data // {
      hosts = { main = [ home api ]; offsite = [ (store "nas" "office") cloud ]; };
    });
    wholeEvenWhenEmpty = (resolve (withUser [ whole ])).nodes.main.wholeHomes == [ "writer" ];
    guestIsSameSite = rejects (data // {
      hosts.main = [ home api cloud ];
      guests.worker = worker // { apps = [ reader (claim "cache" { vault.id = "nearby"; }) ]; };
    });
    missingSourceSite = rejects (data // { hosts = data.hosts // { main = [ api cloud ]; }; });
    unknownParent = rejects (data // { guests.worker = worker // { on = "missing"; }; });
    duplicateMachine = rejects (data // { guests.main = worker; });
    duplicateApp = rejects (withUser [ settings settings ]);
    missingService = rejects (withSystem [ reader ]);
    twoProviders = rejects { hosts.a = [ api ]; hosts.b = [ api ]; };
    sameSocket = rejects (withSystem [ api (claim "other" { offers."work/web" = 5000; }) ]);
    badPort = rejects (withSystem [ (claim "api" { offers."work/api" = 65536; }) ]);
    typo = rejects (withSystem [ (claim "oops" { need = [ "work/web" ]; }) ]);
    badPaths = all badPath [ "../x" "./x" "/srv" "a//b" "a/" "a/../b" "" ];
    parentOverlap = rejects (withUser [ settings (claim "all" { state.all = ".config"; }) ]);
    ambiguousCopies = rejects (withUser [ (claim "x" {
      state.y = { path = "y"; redundancy = { copies = 2; parity = 1; }; };
    }) ]);
    localNeverExported = rejects (data // {
      users.main.writer = [ (claim "private" {
        state.key = { path = "key"; class = "local"; backups = 1; };
      }) ];
    });
  };
  failed = filter (name: !results.${name}) (builtins.attrNames results);
in if failed == [] then results else throw ("failed checks " + builtins.toJSON failed)
