{ pkgs, ... }: {
  environment.systemPackages = [ pkgs.openssl ];
  # Test-only identity, generated on each blank volume.
  systemd.services.probe = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "probe";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    script = ''
      if ! test -e "$STATE_DIRECTORY/identity"; then
        ${pkgs.openssl}/bin/openssl genpkey -algorithm ML-DSA-87 -out "$STATE_DIRECTORY/new"
        mv "$STATE_DIRECTORY/new" "$STATE_DIRECTORY/identity"
      fi
    '';
  };
}
