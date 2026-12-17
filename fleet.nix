inputs: extra:
let
  inherit (inputs) yen resources;
  workspace = yen.mkFlake {
    std = inputs.yen-std;
    inherit (resources) yenModules;
  } ([ ./fleet ] ++ extra);
  facts = assert workspace.yen.ok; workspace.resourceFacts;
  plan = resources.lib.resolve facts;
in {
  inherit plan facts;
  inherit (workspace) modules guestModules;
}
