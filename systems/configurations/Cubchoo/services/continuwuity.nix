{ ... }:
{
  services.matrix-continuwuity = {
    enable = true;
    settings = {
      global = {
        server_name = "strawmelonjuice.nl";
        address = [ "127.0.0.1" ];
        port = [ 6167 ];

        allow_registration = false;
        allow_federation = true;
        trusted_servers = [ "matrix.org" ];

        well_known = {
          client = "https://matrix.strawmelonjuice.nl";
          server = "matrix.strawmelonjuice.nl:443";
        };
      };
    };
  };
}
