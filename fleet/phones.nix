{ yen, ... }: {
  yen = {
    # Only public enrollment facts. A handset is never a build target.
    external.android.use = [ yen.aspects.androidPeer yen.aspects.photoClient yen.aspects.haClient ];
    external.iphone.use = [ yen.aspects.localOnly ];
    aspects = {
      androidPeer.resources.mesh.address = "10.88.0.8";
      localOnly.resources = {};
      photoClient.resources.needs = [ { service = "photos/library"; node = "athena"; mesh = true; } ];
      haClient.resources.needs = [ { service = "ha/ui"; node = "home-assistant"; mesh = true; } ];
    };
  };
}
