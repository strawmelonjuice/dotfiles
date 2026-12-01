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

  # Caddy's admin endpoint is bound to localhost; enable request instrumentation.
  services.caddy.globalConfig = "metrics";

  # Cubchoo currently permits local socket connections via trust. Use a
  # dedicated non-superuser database role with PostgreSQL's monitoring role.
  services.postgresql.ensureUsers = [{ name = "postgres_exporter"; }];
  systemd.services.postgresql-setup.script = ''
    psql -v ON_ERROR_STOP=1 -d postgres -c "GRANT pg_monitor TO postgres_exporter"
  '';
  services.prometheus.exporters.postgres = {
    enable = true;
    listenAddress = "127.0.0.1";
    dataSourceName = "user=postgres_exporter dbname=postgres host=/run/postgresql sslmode=disable";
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
    } {
      job_name = "postgres";
      static_configs = [{
        targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.postgres.port}" ];
        labels.instance = config.networking.hostName;
      }];
    } {
      job_name = "caddy";
      static_configs = [{
        targets = [ "127.0.0.1:2019" ];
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
