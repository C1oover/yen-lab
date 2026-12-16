# Storage intent

A state row can request `performance = { write = "quick"; rest = "bulk"; read = "quick"; };` and either `redundancy.copies = 2;` or `redundancy.parity = 1;`. Omission leaves backend defaults in effect. Apply policy to the actual durable path, after deciding which filesystem owns it. A guest image may be the smallest addressable unit from outside.

The experimental bcachefs translator maps local labels to foreground, background and promotion targets. One or two copies turn erasure coding off. Single parity requests two data replicas with erasure coding on. Unmapped targets and unsupported counts fail. Replacing a preference does not prove that old extents moved. Policy changes may rewrite data. Test only on disposable images.

Run `nix build --no-link -L .#checks.x86_64-linux.storage`. The test uses three serial-labelled images, bcachefs-tools 1.39.7 and the pinned kernel module. It checks effective inherited options and existing and new file hashes across remount. Actual extents, fixed stripe geometry, metadata protection, device-loss recovery and measured performance remain unverified. A disk policy adds no backup site.
