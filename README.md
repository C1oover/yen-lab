# Yen consumer lab

This repository holds two independent, synthetic examples. The framework lives in a separate repository. The hardware names stand for lab roles. All addresses, disks, enrollment paths, DNS names and secrets are synthetic. Do not switch a machine to these outputs.

## Named fleet

- [Athena](fleet/hosts/athena.nix) and [Artemis](fleet/hosts/artemis.nix) select a shared [desktop](fleet/desktop.nix) and a local user. They share Fish, Niri, Zed, Ghostty, Obsidian, Spotify Player, CLI and Nix tooling. The display layouts are distinct. Artemis stays outside the mesh in the baseline.
- [Guest aspects](fleet/guests) select independent machines on Athena. The host selects runners through the resolved guest list. [Systems](systems.nix) projects synthetic bcachefs mounts, reset-root Preservation, permanent guest disks, one offline TAP bridge, separate enrollments and service addresses. No host routing, real disk selection or deployment is configured.
- [Media](media.nix) is a separate optional composition. It demonstrates the original thirteen grants for Nixarr. It does not install the application suite. [Profiles](profiles.nix) evaluates the pinned CUDA Strata and licensed FoundryVTT v14 modules separately. They do not run in the default lab.
- [Enrollment](secrets.nix) uses agenix and optional upstream agenix-rekey. Each enrolled node expects a protected recipient key, its own encrypted AWL identity and verified public peer ID files under `/persist/enrollment`. Pi and the optional GPU profile use separate host ciphertexts for the Strata credential. The ingress credential feeds systemd LoadCredential. Public tunnel autostart is disabled. See [the status and limitations](STATUS.md).

### Intended access

| Receiver | Mesh sender | TCP |
| --- | --- | --- |
| Athena | All enrolled peers | 22 |
| Athena | Pi | 5000, 8081 |
| Pi | Athena | 22 |
| FoundryVTT | Athena, cfingress | 30000 |
| Home Assistant | Athena | 22, 8123 |

Foundry also permits TCP 30000 through its ordinary firewall. This is a declared exception, with no public route on the lab bridge. The mesh remains experimental and grants access at node granularity. No real endpoint, credential or cloud tunnel is required for testing.

### Reproduce

```sh
nix eval --json .#fleet.nodes.athena
nix eval --json .#mediaPlan.nodes.nixarr.incoming
nix eval --json .#profileDrvs
nix build --no-link .#labSystems.athena.config.system.build.toplevel .#labSystems.artemis.config.system.build.toplevel
nix build --no-link .#runners.pi .#runners.cfingress .#runners.foundryvtt .#runners.home-assistant
nix flake check --no-update-lock-file --show-trace -L
```

The fleet check evaluates system derivations, grant sets and optional profiles, and validates Niri using its parser. The mesh test runs three disposable NixOS test machines. It enrolls Artemis for a negative control and uses echo listeners. The appliance check cold-boots a networkless variant of the Home Assistant microVM twice. Only test guests generate keys. [Test enrollment](test-enroll.nix) briefly simulates both the authority and recipient inside a disposable guest. Real deployments must keep the authority separate.

## Workspace recovery slice

A standalone consumer of Yen resources. It adapts the Fish history and settings directories, Zed state directories and home-relative notes vault from an existing desktop configuration. All identities, peers, keys, files and storage are synthetic. Fish runs in the test. Zed and the notes GUI are represented by their data paths only. This recovery fixture imports no desktop or personal secrets.

### Workspace composition

- The writer selects a shared workspace aspect. Each app owns its declarations. The machine selects reset behavior and declares one external storage site.
- The mobile peer is enrolled independently as a reader. A second guest simulates a manually configured Syncthing device. It receives ordinary note data. Private pairing state has a separate local-only path.
- The desktop requests exactly one independent history job for the vault. A third guest simulates a remote append-only HTTPS repository. Its repository password lives only for the test. Never use these bootstrap procedures for real data.
- The desktop uses ext4 under Preservation. It needs no device placement backend. Network keys are generated at runtime. Both transports remain experimental and below the production crypto profile.

Run from this repository with Nix flakes and an x86_64-linux KVM builder.

```sh
nix eval --json .#plan.nodes.desk
nix eval --json .#plan.external.mobile
nix flake check --no-update-lock-file --show-trace -L
nix log .#checks.x86_64-linux.workspace
```

The check boots three disposable guests. It verifies mount ownership and a real Fish universal variable, cold-boots the desktop, checks for disappearance of scratch and survival of its sync identity, then sends a second note. It saves one snapshot, propagates deletion of a note to the reader and restores the original content into a separate verification directory. The active folder remains deleted.

## Development

The framework is a pinned local Git input because it has not been published. The consumer lock follows that revision's Yen, std, Nixpkgs and Preservation dependencies. For another checkout, update the local URL and revision in flake.nix and run `nix flake lock`. Review the lock diff before building. This checkout and its relative file layout are independent of the framework's code. No system switch or live device is required.
