# Reset and Preservation

Resolve placement first. Call `lib.preservation { node = plan.nodes.studio; users = config.users.users; }` with **local** account records containing home and group. The result contains effective `rows` for review and a `preservation` option set for the pinned upstream module. Import `preservation.nixosModules.default` separately. Projecting data does not activate anything.

A persistent root needs no mounts. On reset, granular rows use file or directory binds under `backing` (default /persist). Granular home paths go through Preservation’s user entries so intermediate directories remain writable after reset. Only the declared leaves persist. Whole homes use one private directory and retain all child policy in rows. For native homes supply the verified paths in `durableHomes`. This is a caller assertion. Install native application files with the application's own lifecycle.

Resolve actual primary groups before comparing absolute paths. Missing accounts, ambiguous nesting across scopes, mount/backing overlap and paths outside the adapter's conservative character set fail. The projection is lexical. Before deploying, verify backing availability, actual durability, trusted parent directories, symlink safety and account mappings at activation. Whole homes may retain undeclared data. A bind does not implement redundancy, backups or placement preferences.

Run `nix build --no-link -L .#checks.x86_64-linux.reset` on a KVM test builder. Two disposable guests compare native ext4 with tmpfs backed by a separately labelled ext4 disk. Markers, permissions, mount types and changed boot IDs distinguish persistence from a failed reset. The fixture uses Preservation 00be7f7d.
