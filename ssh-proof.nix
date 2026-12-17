# Reify only security-relevant facts from the resolved fleet. The checker
# verifies the projected policy, not the firewall, credentials or running VMs.
{ inputs, pkgs, fleet, mkFleet }:
let
  inherit (inputs) yen;
  inherit (pkgs) lib;
  checker = pkgs.callPackage (inputs.yen + "/lean/package.nix") {};
  covers = first: last: first <= 22 && last >= 22;
  verify = selection: let
    inherit (selection.plan) nodes external;
    peers = nodes // external;
    admin = name: builtins.any (a: a.app == "administrator") (selection.facts.hosts.${name} or []);
    grants = lib.concatMap (node:
      map (e: e.consumer.node) (builtins.filter (e: e.protocol == "tcp" && covers e.port (e.endPort or e.port)) node.incoming)
      ++ lib.optionals (builtins.any (r: covers r.from r.to) (node.mesh.tcp or []))
        (builtins.attrNames node.mesh.peers)
    ) (builtins.attrValues nodes);
    result = yen.eval {
      args.std = inputs.yen-std;
      modules = [
        ({ yen, ... }: {
          yen = {
            kinds.peer.fields = {
              administrator = yen.types.opt yen.types.bool false;
              ssh = yen.types.opt yen.types.bool false;
            };
            peer = lib.mapAttrs (name: _: {
              administrator = admin name;
              ssh = builtins.elem name grants;
            }) peers;
            invariants.sshRequiresAdmin = { Client }: {
              bad = Client;
              pos = [
                (yen.facts.peer.ssh Client true)
                (yen.facts.peer.administrator Client false)
              ];
            };
          };
        })
      ];
    };
  in assert builtins.all (name: peers ? ${name}) grants;
     assert builtins.elem "athena" grants && builtins.elem "artemis" grants;
     result;
  good = verify fleet;
  # Perturb the actual Yen declarations and rerun the resolver. A vacuous
  # invariant would accept this Android-to-Athena grant too.
  bad = verify (mkFleet [
    ({ yen, ... }: {
      yen.aspects.forbidden = {
        at = yen.external.android;
        resources.needs = [ { service = "admin/ssh"; node = "athena"; mesh = true; } ];
      };
    })
  ]);
  verdict = name: result: pkgs.writeText name (builtins.toJSON result.check.lean);
in
assert good.ok && builtins.length good.check.lean.rules == 1;
assert !bad.ok && builtins.length bad.check.violations == 1;
pkgs.runCommand "yen-ssh-verdict" { nativeBuildInputs = [ checker ]; } ''
  yen-cert-check ${verdict "authorized.json" good}
  rc=0
  yen-cert-check ${verdict "unauthorized.json" bad} || rc=$?
  test "$rc" = 1
  cp ${verdict "authorized.json" good} "$out"
''
