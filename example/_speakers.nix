# Imported explicitly so this fleet stays separate from the studio example.
{ yen, std, instances, count, ... }:
let
  service = "audio/play";
  speakers = instances { prefix = "speaker"; inherit count; } {
    workloads = [ yen.workload.playback ];
  };
in {
  imports = [ std.modules.all ../adapters/yen.nix ];
  yen = {
    host = speakers // { controller.use = [ yen.aspects.remote ]; };
    workload.playback.use = [ yen.aspects.player ];
    aspects.player.resources = {
      state.settings = "/var/lib/player";
      offers.${service} = { port = 5000; perNode = true; };
    };
    aspects.remote.resources.needs = [ { inherit service; select = "all"; } ];
  };
}
