# Workloads and instances

Select a single app with ordinary Yen `use`. When several aspects belong to one execution boundary, put their selection in a named workload. Place that workload on a host, guest or user through its `workloads` list. A guest remains a machine with its own placement and can run several workloads.

```nix
{ yen, instances, ... }: {
  yen = {
    host = instances { prefix = "speaker"; count = 20; } {
      workloads = [ yen.workload.playback ];
    };
    workload.playback.use = [ yen.aspects.player ];
    aspects.player.resources.state.settings = "/var/lib/player";
  };
}
```

Pass `instances = resources.lib.instances;` to `yen.mkFlake` as in [the flake](../flake.nix). The helper expands one ordinary declaration into names from `speaker-1` through `speaker-20`. Counts are nonnegative integers. Use a lowercase DNS label prefix. Count zero removes the declarations. Increasing the count preserves earlier names. Decreasing it removes the highest ordinals from the plan. Never treat a removed or reused ordinal as proof of device identity or permission to delete its data.

## Boundaries

Yen spawns only selected groups. The planner records membership, and state and service subjects retain the originating app. A workload is local to the node and optional user. Selecting one app twice in that scope fails. Moving an app between groups in the same scope preserves its state ID. Moving it to another node or user requires migration review. Root, home, site and vault policy belong outside the group.

Group members may eventually share access. Treat grouping as a security decision. This API models intended membership only. There is no process isolation or implicit service grant. Keep workload aspects focused on resources. Normal Yen module routing still applies to other sinks.

## Verification

Run `nix eval --json .#integration` for repeated plans and host, guest and user selection. Run `nix build --no-link -L .#checks.x86_64-linux.instances` for two independent VM state directories booting the same test system. Both generate fresh test keys on first boot and preserve them across a cold restart. Physical enrollment, cloning existing disks and recovery of a replaced device require separate workflows.
