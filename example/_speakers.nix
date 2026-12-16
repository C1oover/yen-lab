# Imported explicitly so this fleet stays separate from the studio example.
{ yen, std, instances, count, ... }: {
  imports = [ std.modules.all ../adapters/yen.nix ];
  yen = {
    host = instances { prefix = "speaker"; inherit count; } {
      workloads = [ yen.workload.playback ];
    };
    workload.playback.use = [ yen.aspects.player ];
    aspects.player.resources.state.settings = "/var/lib/player";
  };
}
