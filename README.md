# Yen resources

An experimental, plan-only Nix library for local state, service access and encrypted backup placement. **No machine changes.** There is no filesystem, network, identity or backup executor here.

An application describes what it owns in the same Yen aspect as its other configuration.

```nix
{ yen, ... }: {
  yen.aspects.editor.resources.state = {
    settings = ".config/zed";
    data = ".local/share/zed";
  };
}
```

Select the editor for a user. The deployment supplies the machine, user and aspect name. The owner defaults to that account. The same application can live on a persistent system, a machine with a reset root or a user with a persistent home. Only placement changes.

## How it fits together

1. Yen selects aspects for concrete hosts, guests and users. `adapters/yen.nix` collects one `resources` sink per scope. The shape of Yen metadata is confined to this file.
2. `default.nix` takes generated facts and checks scopes. `lib/state.nix` normalizes paths, `lib/backups.nix` picks candidate destinations and `lib/services.nix` links requests to offers.
3. `plan.nodes.<name>` holds the relevant slice. The same edge appears in the consumer's outgoing list and provider's incoming list. Global facts and plans are private build diagnostics. Never embed them wholesale in an OS closure.
4. A future renderer must prove it can enforce each requested property. A plan with `stage = "intent"` is never operational authorization or evidence that data is protected.

## Try the draft

Run the pure checks from this directory. They use builtins only, without flake inputs or a daemon build.

```sh
nix-instantiate --eval --strict --json tests/default.nix
```

The flake is a separate Yen integration example. It exposes `lib.resolve`, `yenModules.resources`, `tests`, `plan` and `integration`. With flakes enabled, resolve and review the two upstream inputs together before depending on them.

```sh
nix flake lock
nix eval --json .#integration
nix eval --json .#plan.nodes.studio
nix eval --json .#plan.nodes.worker.outgoing
```

The expected example has one guest, one search request, two editor directories, a documents directory and two encrypted-copy proposals. All data is synthetic. The `_` helpers are explicitly imported, so they stay outside Yen's module scan.

**Validation status.** No Nix executable was available when drafting this package. The 31 checks and the example were exercised with a separate approximate local model of the Nix subset and simulated Yen inputs. Real Nix evaluation, the selected Yen revision and its output/element shapes remain unverified. No lockfile or production compatibility claim is supplied.

## Read and extend

- [Declaration reference](docs/declarations.md) covers defaults, conflicts and placement.
- [Boundaries and release checks](docs/release.md) defines what future renderers must guarantee.
- [Example](example) separates reusable apps, people, places and an external repository. These directories are for navigation only.
- [Pure checks](tests/default.nix) contain synthetic adapter inputs for regression tests. Those fixtures are never loaded as deployment data.

Use the [Yen sink reference](https://yen.oeiuwq.com/behavior/sinks-and-reducers/) and [guest recipe](https://yen.oeiuwq.com/recipes/guests-and-cross-host/) when updating the adapter. Keep the public declaration format stable across those updates.
