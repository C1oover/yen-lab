# Work queue

## First usable slice

- [x] Replace ordinal names and custom workload scopes with independent declarations and Yen composition.
- [x] Retain request and offer origins. Distinguish intended access from runtime evidence.
- [x] Host-selected bcachefs policy on existing mounts, with effective readback and failure tests.
- [x] One explicit synchronization binding with read-only and read-write roles. Keep backups independent.
- [x] Extract the protected transport backend and exercise revocation on receiver activation.
- [x] Test an independent consumer using synthetic user state and actual NixOS boots.
- [x] Opt-in node mesh with scoped TCP and UDP ranges, manual peer enrollment and receiver revocation.

## After the slice

- Before enabling unattended privileged activation, verify trusted mount sources, owner mapping, symlink and concurrent path changes. Whole home means the entire home. Any extra tmpfs is local NixOS policy.
- Plain ext4 requires no adapter for ordinary files. Evaluate Btrfs, ZFS and ext4-specific capabilities only when needed. Keep backend selection with the host. Cover snapshots, send/receive, consistency, retention and restore separately.
- Exercise existing extents, metadata, device loss and recovery on disposable bcachefs volumes. Compare requested policy with physical results.
- Keep offline drive receipts, cloud transport, capacity, rollback evidence, retention and tested replacement restores distinct from live sync. A RAID label cannot establish site independence.
- Exercise source-address spoofing resistance, pinned endpoint rotation and PQ protection over the carrier. Test real external enrollment, key rotation, phone interoperability, protected discovery and offline revocation. Guest provisioning and identity delivery belong to machine adapters.
- Provide plan inspection, origin explanations and semantic change reports. Keep observed runtime state separate. Measure closure size and build minimal images for tiny devices without deleting live store paths.
- Before publishing an app, document required identities, durable paths, permissions, safe defaults, recovery, upgrade and removal tests. Avoid personal paths and credentials. See [release gates](release.md).
