# Development status

Current checkpoint — 75 pure checks and real Yen selection passed for host, guest and user workloads. The instances VM test verified separate identities and persistent state on one build. Next add explicit repeated service offers and scoped requests. See [workloads](workloads.md).

Verified implementation **1a4f1ba** on x86_64-linux with Nix 2.35.6. Original staged prototype preserved as c613576. It passed 31 assertions but omitted empty machines and had no build checks. The bridge now anchors selected machine scopes. Yen and std are pinned together at eeaf17e7.

- **Evaluation** — all 62 pure assertions, 12 expected diagnostic messages and real Yen fixtures passed. Both built JSON reports match direct evaluation. Statix and deadnix passed.
- **Boot** — a native guest and a reset guest each booted twice. Only the reset guest lost the undeclared marker. Declared file and directory contents and permissions survived.
- **Network** — three guests verified a protected request, denial for an unrelated peer, blocked direct backend, weak profile refusal, reconnect, receiver revocation and separate public ingress.
- **Storage** — bcachefs effective options and data hashes survived remount on synthetic disks. Physical stripe geometry and device-loss tolerance are open.
- **Recovery** — an append-only vault denied deletion. With the source powered off, wrong credentials and missing packs failed. Independent verified restore matched the original data and metadata.

Run the [README checks](../README.md#development) in order. All six flake targets passed, with VM derivations matched to individual run logs. Use the per-concept docs for limits. Production rendering stays disabled. Next validate trusted parent directories and symlink handling before moving from lexical Preservation projection to activation. Mesh lifecycle and independent rollback evidence remain release gates.
