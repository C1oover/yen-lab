# Development status

Development on x86_64-linux, Nix 2.35.6. Original seed c613576. Yen and std pinned together at eeaf17e7. Consumers own their machines. There are no system outputs.

## Verified

- **Evaluation** — 107 pure checks including negative cases, 23 diagnostic checks and real Yen selection. Statix and deadnix passed. Schema 2 uses ordinary aspect composition, user-relative state on hosts and guests, request and offer origins, and manually enrolled external peers. See [migration notes](workloads.md).
- **Composition** — independent declarations selected the same VM derivation. Two guests retained distinct identities and data through cold boots. Distributed builds failed before authorization and succeeded afterward with zero client build slots.
- **Storage** — native and reset guests distinguished persistence from scratch. Nested granular home binds use Preservation’s per-user API to keep parent directories writable without persisting sibling files. Three synthetic bcachefs disks exercised explicit placement, redundancy settings, existing and new files, remount checks, refusal of substituted paths and a frozen read-only snapshot.
- **Network** — a TLS 1.3 control comparing classic and hybrid key exchange, two stunnel endpoints, a private client socket, unrelated peer denial, blocked direct backend, weaker profile refusal, reconnect, receiver activation and independent public ingress. The separate consumer also exercised [AWL](mesh.md) with synthetic encrypted identities, pinned peers, a real TUN, receiver-side TCP and UDP grants, bypass denial, reconnection and revocation by NixOS activation. The compatibility mesh lacks the production cryptographic guarantees.
- **Sync** — two Syncthing guests exercised bidirectional and one-way folders and restart. Native TLS negotiated AES-128-GCM. Keep the adapter isolated.
- **Recovery** — managed and external HTTPS bindings produced the same Restic task. An append-only vault denied deletion. With the source powered off, independent restore verified data and metadata. Wrong credentials and withheld packs failed.

Run [README checks](../README.md#development). Nine flake checks passed. Seven VM derivations have successful run logs, including cached runs. A separate consumer uncovered module recursion and pin delivery issues, both fixed here. Production activation remains gated by [release checks](release.md). See the [queue](todo.md) for next work.
