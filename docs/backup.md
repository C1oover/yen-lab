# Backup and independent recovery

Request `backups = 1;` on a private state row for one extra site. Eligible vaults are chosen deterministically. External providers stay local to their uploader. See [selection rules](declarations.md). The source gets a proposed job. The receiver gets no source path. A site count records intent only.

Run `nix build --no-link -L .#checks.x86_64-linux.backup`. The external and managed variants resolve to the same test job. The external binding drives the test against a synthetic append-only rest-server over authenticated HTTPS. The recovery guest initializes restic format 2, retains a separate password and delivers a second password wrapped to a fresh age recipient. Both clients have distinct transport credentials. Keys and passwords exist only at test runtime.

The uploader captures a snapshot ID. The test checks for ciphertext at the vault, requires HTTP 403 on source deletion and removes source credentials before powering it down. Recovery rejects a wrong password and fails with data packs withheld. After they return, it checks all data, restores that exact ID with verification and compares content, ownership, permissions, timestamp and symlink. A local-only sibling stays out.

## Limits

Restic 0.20.0 uses AES-256-CTR content encryption, Poly1305-AES authentication (including a 128-bit AES key) and scrypt-based key wrapping. Both repository passwords unlock the same repository. The writer can read its history. The fixture uses age for bootstrap and TLS 1.3 with a pinned classical server certificate. These do not satisfy the full production profile. The test driver retains the expected snapshot ID only for this run.

Production jobs stay disabled pending an approved crypto profile, independent authenticated history and rollback detection, verified capacity, retention and restore drills. Never retire an old destination based on a planner change. Verify a replacement restore first.

## External HTTPS repository

Declare `resources.vault = { id = "archive"; externalSite = "offsite"; };` in an aspect selected on the uploader. Use `lib.experimental.restic { inherit job rows; external.archive.host = "vault.example.invalid"; }` with one planned job and effective rows. The result gives a local source path and a REST repository URL using the vault ID as the repository directory. Set `external.archive.port` to override 443. An unbound external destination fails. Keep credentials, TLS pins, repository initialization, scheduling and recovery authority separate. A hosted provider must implement the REST protocol to use this adapter. This does not enroll any provider or contact a cloud service.

For shared data, request history on one chosen writer. Other members opt into sync independently. Sync propagates deletion and is never counted as an independent recovery copy.
