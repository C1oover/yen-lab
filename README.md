# Yen consumer lab

This branch holds two independent, synthetic examples. The reusable [framework](https://github.com/C1oover/yen-lab/tree/main) lives on `main`. The two branches have independent histories. The hardware names stand for lab roles. All addresses, disks, enrollment paths, DNS names and secrets are synthetic. Do not switch a machine to these outputs.

## Named fleet

- [Athena](fleet/hosts/athena.nix) and [Artemis](fleet/hosts/artemis.nix) select a shared [desktop](fleet/desktop.nix) and a local user. [Applications](fleet/apps.nix) opt into user state and [Home Manager settings](home). Each computer has a local display layout, loader and optional [hardware profile](hardware). The baseline is a lab build without real hardware enrollment.
- [Guest aspects](fleet/guests) select independent machines on Athena. The host selects runners through the resolved guest list. [Systems](systems.nix) projects synthetic bcachefs mounts, reset-root Preservation, permanent guest disks, one offline TAP bridge, separate enrollments and service addresses. No host routing, real disk selection or deployment is configured.
- [Media](media.nix) is a separate optional composition. It demonstrates the original thirteen grants for Nixarr. It does not install the application suite. [Profiles](profiles.nix) evaluates the pinned CUDA Strata and licensed FoundryVTT v14 modules separately. They do not run in the default lab.
- [Enrollment](secrets.nix) uses agenix and optional upstream agenix-rekey. Each enrolled node expects a protected recipient key, its own encrypted AWL identity and verified public peer ID files under `/persist/enrollment`. Pi and the optional GPU profile use separate host ciphertexts for the Strata credential. The ingress credential feeds systemd LoadCredential. Public tunnel autostart is disabled. See [the status and limitations](STATUS.md).

### Intended access

| Receiver | Mesh sender | TCP |
| --- | --- | --- |
| Artemis | Athena | 22 |
| Athena | Artemis | 22, 22000 |
| Athena | Android | 2283 |
| Home Assistant | Android | 8123 |
| Athena | Pi | 5000, 8081 |
| Pi | Athena, Artemis | 22 |
| FoundryVTT | Athena, cfingress | 30000 |
| Home Assistant | Athena | 22, 8123 |
| Home Assistant | Artemis | 22 |

Foundry has no ordinary firewall exception. The optional ingress process stays off. The iPhone has no mesh identity or grants. No handset is a build target. The optional media fixture is outside this fleet. The mesh remains experimental and grants access at node granularity. See [review decisions](CHOICES.md) before changing any grants.

### Administrative access

Both computers select [administrator](fleet/admin.nix), request each other explicitly and receive mesh grants to the two guest SSH services. Application access is separate. Enroll each client key and pin each host key independently. The [desktop daemon](admin-ssh.nix) permits only the named account with interactive password and root logins disabled. No real keys are shipped. Guest grants describe reachability, and do not provision accounts.

The [Yen invariant](ssh-proof.nix) projects TCP 22 grants from the resolved fleet, including ranges and mesh-wide allowances. It checks every source against the administrator selection. The pinned upstream Lean verifier must accept this verdict and reject an Android SSH request added to the same fleet. This proves a property of the projected facts. The projection, OpenSSH and firewall still require executable tests.

### Local state

The reset-root composition assumes a provisioned bcachefs subvolume at `/persist/live` and a private sibling `/persist/snapshots`. Daily and pre-switch snapshots cover the granular binds in `live`. They exclude guest disks, models, enrollment and the separate box user. Pre-switch checks call the running generation's service and fail the switch on error. Test the transition separately before adopting it.

For the vault, provision a separate Syncthing home on each computer under `~/.local/state/syncthing` and pin the opposite public ID at `/persist/enrollment/sync/<peer>`. The service owns its generated configuration. Only Athena accepts overlay connections on 22000. Run `vault-git init` once per computer before using `vault-git add` and `vault-git commit`. The two indexes and histories stay local.

Photo history includes the Immich library and a PostgreSQL dump. The repository name ends in `.invalid`. Its server must independently enforce append-only access and hold no client encryption secrets. There is no real backup target.

### Reproduce

```sh
nix eval --json .#fleet.nodes.athena
nix build --no-link -L .#checks.x86_64-linux.{sshPolicy,mesh,session}
nix eval --json .#mediaPlan.nodes.nixarr.incoming
nix eval --json .#profileDrvs
nix build --no-link .#labSystems.athena.config.system.build.toplevel .#labSystems.artemis.config.system.build.toplevel
nix build --no-link .#runners.pi .#runners.cfingress .#runners.foundryvtt .#runners.home-assistant
nix flake check --no-update-lock-file --show-trace -L
```

The fleet check evaluates system derivations, grant sets and optional profiles, and validates Niri using its parser. The mesh check boots four Linux VMs. It runs AWL, OpenSSH and Syncthing, with echo services for other port checks and one Linux surrogate for Android. The browser check tests same-origin cookie and local storage behavior. The [session check](session-test.nix) boots the Artemis desktop modules offline, with a disposable login and nested Wayland display. It exercises Home Manager, a real user shell, program behavior, Dux startup and a Ghostty window running Yazi. The home check uses disposable ext4 and the Artemis state projection. The appliance check cold-boots a networkless Home Assistant guest twice. [Test enrollment](test-enroll.nix) simulates both authority and recipient inside disposable guests. Keep real authorities separate.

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

The framework input pins a GitHub revision on `main`. The consumer lock follows that revision's Yen, std, Nixpkgs and Preservation dependencies. For a local framework edit use `nix flake check --override-input resources path:../yen-resources`. Before publishing, pin the reviewed GitHub commit in flake.nix and run `nix flake lock`. Review the lock diff before building. This checkout and its relative file layout are independent of the framework's code. No system switch or live device is required.
