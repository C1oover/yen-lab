# Development status

The `lab` branch pins the public framework revision `7b60a5b`. Start with [choices](CHOICES.md), [reproduction](README.md) and [remaining work](TODO.md). Do not deploy it.

## Evidence on x86_64-linux

| Level | Scope |
| --- | --- |
| Evaluation | Six default NixOS systems, separate hardware, GPU and licensed profiles, and a separate composition with thirteen media grants. Both Niri configurations passed the parser. |
| Build | Athena and Artemis system closures and four runners. Helium, Tesseract and the DragonFruit installer built. Both Artemis display patches apply without fuzz to pinned Linux 6.18.68. No custom kernel or physical boot was tested. |
| User state | A disposable ext4 machine using the Artemis projection checked writable bind mounts and parents, Zsh syntax, separate box account access denial and reset across two boots. A nested home regression also runs in the independent framework. |
| Session | The Artemis modules activated Home Manager and launched Niri nested on a headless Weston display. Dux reached active state. A Ghostty window opened with Yazi running. Zsh exercised fd, rg, rga, fzf, bat, eza, Git with delta, zoxide, nixfmt, a synthetic mpv tone with null audio, and a conventional dynamic loader path via nix-ld. |
| Browser | Non-root Helium under Xvfb retained the same-origin cookie and local storage in space 01, isolated them from 02 and admin, and rejected invalid profiles and sandbox overrides. No real account or extension was used. |
| Network | Four isolated Linux test machines ran AWL. Both computers executed OpenSSH commands as the lab user on the opposite host using pinned host keys and hybrid ML-KEM-768 plus X25519 exchange. Missing credentials, underlay access, Pi and the phone surrogate were denied. The surrogate reached the photo port only among its tested private grants. Echo listeners stand in for the photo and inference services. Receiver changes revoked Pi access. |
| Policy | Yen and its Lean checker accepted the resolved SSH policy and rejected a synthetic Android grant. The independent framework TLS check negotiated classical and hybrid groups under TLS 1.3, then enforced hybrid on the protected listener. |
| Enrollment | Synthetic age recipients and AWL identities, upstream rekey helpers, wrong-recipient refusal, permission checks, recipient replacement and duplicate pin refusal. No external authority or phone was enrolled. |
| Vault | Syncthing transferred notes both ways over AWL. The phone was denied port 22000. The original Git commit survived a remote edit and no Git index appeared in the replica. |
| Appliance | The independent offline Home Assistant QEMU test checks HTTP 8123 and identity after a cold restart. No radio or phone integration. |
| Recovery | Separate workspace fixture with Fish, reset, a read-only Syncthing replica, synchronized deletion and an independent Restic restore. No restore of Immich, the computer vault or either desktop was demonstrated. |

The session test uses a disposable automatic login and software rendering. Niri rejected software EGL on the direct DRM backend. Hardware graphics, login authentication, lock and the combined host/guest topology remain unverified. The licensed Foundry package, CUDA profile, radio access, real tunnels, hardware signing and clocks are outside these tests. Stylix emits a release mismatch warning with the pinned development NixOS and Home Manager. Keep it visible. No real data belongs on the experimental network.
