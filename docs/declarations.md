# Declaration reference

One `resources` contribution per named aspect and deployment scope. A subject is the machine, optional account and aspect. A local state ID adds the state key. A path change keeps the ID. Renaming a subject or moving an application may change it and needs migration review.

## State

```nix
resources.state.profile = ".local/share/my-app";
```

An entry requests survival across resets. Omission makes no assertion about erasure. In a user context, paths are relative to the effective home. In a machine context, paths are absolute. Keep paths as strings. Unknown fields, dot components, repeated separators and overlaps within one account scope are rejected. The renderer must also check final absolute paths across scopes and prevent symlink escapes.

| Key | Meaning and default |
| --- | --- |
| `path` | Required. A string entry expands to this field alone. |
| `kind` | `"directory"` by default. `"file"` is available. |
| `owner` | Placed user, otherwise the aspect's `resources.runAs`, otherwise root for system state. |
| `group`, `mode` | Null group defers to the actual owner's primary group. Directories use `0700` and files `0600` unless overridden. |
| `class` | `"private"` permits explicit encrypted backups or explicitly authorized plaintext sync. `"local"` forbids export. Classification alone grants no remote read access. |
| `dataset` | Optional logical name like `"writer/papers"`. It confers no sharing rights. |
| `sync` | Optional `ro` or `rw` for private directories with a dataset. Omission grants nothing. |
| `backups` | Number of additional independent off-site ciphertext targets. Defaults to zero. |
| `performance` | Optional `write`, `rest`, `read` labels for initial writes, background placement and read promotion. |
| `redundancy` | Optional `copies` or `parity` as a positive count. The two forms are exclusive. |

A machine policy may set `resources.root = "reset"`. Default `"persistent"` assumes a durable root. A user can select `resources.home` on that machine.

| Home mode on reset root | Plan |
| --- | --- |
| `"granular"`, default | One bind intent per entry |
| `"whole"` | One durable home, all child facts retained |
| `"native"` | A separate, already durable home, with no bind needed |

The renderer must establish the actual backing store. A reset root plus an unverified native home must fail before activation. A whole home may keep undeclared data. A strict temporary path would need separate volatile storage and is outside this draft.

## Local bindings

Define a reusable function in an underscore-prefixed file like `example/people/_papers.nix`. It takes only a local path. Each deployment calls it independently.

```nix
# User aspect selected on one workstation
resources.state.papers = import ../people/_papers.nix "Documents" // {
  backups = 2;
  performance = { write = "fast"; rest = "capacity"; };
  redundancy.parity = 1;
};
```

```nix
# Independent system aspect on a different deployment, if desired
resources.state.papers = import ../people/_papers.nix "/srv/papers" // {
  owner = "writer";
  redundancy.copies = 2;
};
```

These are two local paths. A backup vault needs no papers binding at all. Creating a second binding never copies or syncs contents. See [explicit sharing](sync.md) for separate sync authorization.

## Service relationships

A reusable contract is a plain value such as `"catalog/search"` in a file beside its provider. The prefix identifies a logical scope. Keep it independent of physical placement. Applications can import a shared value or take it as a parameter. [Provider](../example/apps/search/provider.nix) and [consumer](../example/apps/reader.nix) show both ends.

```nix
# Provider
resources.offers."catalog/search" = 5000;
# Consumer in a different aspect
resources.needs = [ "catalog/search" ];
```

See [mesh access](mesh.md) for explicit node-level access on both ends. Ordinary declarations keep their application-level requirement.

An integer denotes TCP. An explicit offer accepts `{ protocol = "udp"; port = 5353; }`. By default the contract has one provider. A string request always requires exactly one match. A socket belongs to just one offer per node, protocol and port. An unused offer grants nothing.

For a service repeated across nodes, opt in at every provider and choose the intended recipients at the consumer. See [the test fixture](../tests/fixtures/replicas.nix).

```nix
resources.offers."example/status" = { port = 5000; perNode = true; };
# In the consumer aspect
resources.needs = [ { service = "example/status"; select = "all"; } ];
```

| Request field | Providers selected during evaluation |
| --- | --- |
| `node = "replica-2";` | That specific node |
| `select = "local";` | The consumer's own node |
| `select = "parent";` | The guest's current host |
| `select = "any";` | One stable choice by rendezvous hashing |
| `select = "all";` | Every provider, including future additions |

Each match yields one directed edge in both node plans. Review membership changes as authorization changes. With `any`, adding a provider can only move clients to that provider. There is no health probing or runtime failover. Missing matches, mixed protocols, multiple providers on one node and repeated requests by one subject fail evaluation. The selectors describe intent only. They open no ports.

## Automatic backup candidates

A physical host declares its actual failure site once, e.g. `resources.site = "office"`. Guests inherit it. A storage service can publish `resources.vault.id = "office-archive"`. A separate local uploader aspect can expose `resources.vault = { id = "remote"; externalSite = "provider-a"; };` without creating a fake server. Internal vault offers are available for private ciphertext placement across this configuration. External offers are scoped to their uploader machine.

The planner excludes the source site, sorts eligible offers by a deterministic hash of state ID and vault ID, then takes at most one per site. It rejects insufficient diversity. This is a conservative site rule. It cannot infer geography, common administrators, account recovery dependencies, capacity or provider integrity. Site names are assertions to verify. No job is scheduled, no key is created and no recipient gets read access.
