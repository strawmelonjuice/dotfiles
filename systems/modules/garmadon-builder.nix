# Lily's PC builds arm packages for us, so the Pi doesn't have to. If it's off,
# they're built here like before.
{
  nix = {
    distributedBuilds = true;
    settings = {
      # It downloads what it needs from the cache itself.
      builders-use-substitutes = true;
      connect-timeout = 5;
    };
    buildMachines = [
      {
        hostName = "garmadon-builder";
        protocol = "ssh";
        sshUser = "cubchoo";
        sshKey = "/etc/ssh/ssh_host_ed25519_key";
        systems = [ "aarch64-linux" ];
        supportedFeatures = [ "big-parallel" ];
        maxJobs = 4;
        speedFactor = 10;
      }
    ];
  };
  programs.ssh = {
    extraConfig = ''
      Host garmadon-builder
        HostName 100.67.67.1
        Port 2222
        HostKeyAlias garmadon-builder
        IdentitiesOnly yes
        ConnectTimeout 5
    '';
    knownHosts.garmadon-builder.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFGbvqWbLuvh6sBKXh4RGs0ihTx1UE42BY3MMPBLpNrP";
  };
}
