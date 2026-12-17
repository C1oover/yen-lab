# Development status

Current work is tracked in [the queue](todo.md). Schema 2 retires the custom workload and count APIs. The earlier baseline below is historical.

Implementation **ce79a43**, x86_64-linux, Nix 2.35.6. Original prototype preserved at c613576. Yen core and std are pinned together at eeaf17e7. Keep this a framework. Consumers supply systems and deployment policy. The flake exposes no system configurations.

## Verified

- **Evaluation** — 95 pure checks, 23 expected diagnostic messages, real Yen host, guest and user selection. Original example plan unchanged. Both JSON reports, statix and deadnix passed.
- **Composition** — [workloads](workloads.md) and [service selection](declarations.md) cover repeated instances, named, local, parent, one and all providers. Adding a 21st replica preserved the prior 20 plans. The first and twentieth selections produced the same VM test derivation. Two guests booted it and retained different identities and markers after cold restarts.
- **[Distributed builds](builders.md)** — two guests used Yen std and Nix. The client failed before authorization and succeeded afterward with zero local jobs. Both stores contained the test payload.
- **Reset and network** — cold boots distinguished native and reset storage. Declared permissions and contents survived. Three guests exercised protected access, denial, transport loss, revocation and public ingress.
- **Storage and recovery** — bcachefs options and hashes survived remount. A vault denied deletion. With the source off, independent restore verified data and metadata. Wrong credentials and missing packs failed.

Run the [README checks](../README.md#development). All eight flake checks passed. Six VM derivations match successful execution logs, including cached runs.

## Next

Validate trusted parent directories and symlink handling before activation of Preservation projections. Keep production rendering disabled. Workload membership and service selection describe intent. Process isolation, mesh lifecycle, rollback evidence and disk loss remain open. See [release gates](release.md).
