# Consumer-only experiment

Keep app and machine selections here. Change the reusable framework in its own repository and explicitly pin the reviewed Git revision here. Check both worktrees before editing. Use only disposable NixOS test guests and synthetic credentials. Never activate on the builder. Follow README.md and keep TODO.md current. The consumer uses experimental transports and cannot be deployed safely as-is.

Read STATUS.md before continuing. Keep the two fixtures independent. Put machine, application and enrollment decisions here. Leave the core library free of machine names and private dependencies. Test AWL only on isolated networks with generated identities. Run the README checks and distinguish evaluation, build, boot, service access and recovery. Do not fetch licensed assets, provision real tunnels or enable public bootstrap in tests.
