# The remote-write password must be provisioned outside the Nix store.
{ config, ... }:
{
  services.prometheus.exporters.node = {
    enable = true;
    listenAddress = "127.0.0.1";
    enabledCollectors = [ "systemd" "processes" ];
    extraFlags = [ "--collector.systemd.enable-restarts-metrics" ];
  };

  # SMART access is hardware-dependent; restrict the exporter to Cubchoo's disk.
  services.prometheus.exporters.smartctl = {
    enable = true;
    listenAddress = "127.0.0.1";
    devices = [ "/dev/sda" ];
  };

  services.prometheus = {
    enable = true;
    checkConfig = "syntax-only";
    listenAddress = "127.0.0.1";
    port = 9090;
    retentionTime = "15d";
    globalConfig = {
      scrape_interval = "15s";
      external_labels.host = config.networking.hostName;
    };
    scrapeConfigs = [{
      job_name = "node";
      static_configs = [{
        targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.node.port}" ];
        labels.instance = config.networking.hostName;
      }];
    } {
      job_name = "smartctl";
      static_configs = [{
        targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.smartctl.port}" ];
        labels.instance = config.networking.hostName;
      }];
    }];
    remoteWrite = [{
      url = "https://grafana.peoni.es/remote-write";
      basic_auth = {
        username = "push";
        password_file = "/var/grafana-push-token";
      };
    }];
  };
}
