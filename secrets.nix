# Deployment inputs stay outside Yen. A provisioner supplies ciphertext and an
# independent recipient key on each machine's protected persistent volume.
{ inputs, root ? "/persist/enrollment", rekey ? null }:
{ config, lib, ... }: {
  imports = [ inputs.age.nixosModules.default ] ++
    lib.optional (rekey != null) (import (inputs.rekey + "/modules/agenix-rekey.nix") inputs.nixpkgs);
  age = {
    identityPaths = [ "${root}/recipient" ];
    secrets.awl = {
      mode = "0400";
    } // (if rekey == null then { file = "${root}/identity.age"; }
          else { rekeyFile = rekey.ciphertext; });
  } // lib.optionalAttrs (rekey != null) {
    rekey = {
      inherit (rekey) hostPubkey masterIdentities localStorageDir;
      storageMode = "local";
    };
  };
  systemd.services.awl = lib.mkIf config.systemd.sysusers.enable {
    requires = [ "agenix-chown.service" ];
    after = [ "agenix-chown.service" ];
  };
}
