# Building for another machine

Keep three decisions separate. A host selects a system, Nix chooses a compatible builder, and deployment decides where to activate the result. A builder needs the inputs to a derivation. It has no reason to receive the target's runtime identity or deployment credentials.

[The test fixture](../tests/fixtures/builders.nix) uses the upstream `std.kits.remote-builders` assembly. A consuming deployment can select the same kit independently. The kit emits ordinary NixOS modules for a builder and a client. Nix schedules suitable derivations using `nix.buildMachines`. No resource declaration, guest placement rule or application service grant is involved.

**Trust boundary.** The pinned kit adds the build account to Nix's trusted users. That gives it root-equivalent power on the builder. Keep the pool dedicated to trusted clients and trust the builder with the build inputs and results. An SSH forced command alone cannot make arbitrary clients safe. Name resolution, SSH access, host key pinning, transport policy and key provisioning remain deployment responsibilities. Never put a private key in a derivation.

## Verification

Run `nix build --no-link -L .#checks.x86_64-linux.builders`. [The test](../tests/builders.nix) passes Yen's NixOS modules to two disposable guests. The client has zero local build slots and both guests disable substitution. The test driver exchanges public keys over the console. Only after authorization can the client build a small payload over SSH. Both guests must register the output and read the expected contents.

This is a same-architecture scheduling test. A different target architecture requires a suitable native builder, compatible emulation or explicit cross-compilation. The test says nothing about production mesh security or activation on a device.
