# Storage policy

The host selects the backend. A plain persistent ext4 volume needs no special module for ordinary files. Preservation owns binds on reset systems. Select the durable path on the underlying filesystem when applying storage options.

```nix
imports = [ (resources.lib.bcachefs {
  mount = "/data";
  rows = projection.rows;
  targets = { quick = "fast"; bulk = "capacity"; };
  before = [ "writer.service" ];
  snapshot = { source = "/data/notes"; directory = "/data/snapshots"; };
}) ];
```

The host provisions the mount and paths first. Supply effective absolute rows on this mount, with declared targets mapped to bcachefs labels. One policy service per host. A row outside the mount with placement or redundancy intent fails. Accounts, filesystem creation, formatting, mount trust and choosing the correct volume belong to the host. A guest image may be the smallest addressable unit from outside.

`performance.write`, `rest` and `read` map to foreground, background and promotion targets. One or two copies turn erasure coding off. Single parity requests two data replicas with erasure coding on. Unmapped targets and unsupported counts fail. The service runs after local mounts and tmpfiles. List dependent services in `before` to make them require successful policy activation. It checks the filesystem, opens paths without following symlinks, sets explicit bcachefs attributes and reads back effective values. Directories provide inheritance to future files. Removing a declaration leaves existing attributes in place.

Opt into `existing = true;` only on a quiescent tree under trusted management. It also walks existing children, skips interior symlinks and refuses nested mounts and multiply linked files. Changes can trigger background rewriting. Errors can leave partial changes. Investigate and rerun before starting writers. No atomic migration or reconciliation of old extents is promised.

Optional `systemctl start yen-snapshot` creates a UTC-stamped read-only copy of an existing subvolume. Provision a separate root-owned mode 0700 destination directory and keep all ancestors trusted. Quiesce databases separately. Scheduling, retention and replication are separate decisions. A snapshot on this disk adds no backup site.

Run `nix build --no-link -L .#checks.x86_64-linux.storage` for policy readback on existing and new files, remount hashes, rejected paths and snapshot isolation on three labelled images. Actual stripe geometry, metadata protection and device loss remain unverified.
