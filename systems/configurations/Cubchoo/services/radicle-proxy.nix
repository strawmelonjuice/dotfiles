{ pkgs, ... }: {
  systemd.services.rad-proxy-sync = {
    description = "Auto-fetch Radicle proxied repositories";

    # The wrapper needs root only for systemd control; git/rad run as mar.
    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };
    script = ''
      set -euo pipefail
      exec 9>/run/lock/cubchoo-radicle-backup.lock
      # Skip this timer run if backups or another sync hold the lock.
      if ! ${pkgs.util-linux}/bin/flock -n -x 9; then
        echo "Backup or proxy sync already running; skipping"
        exit 0
      fi
      started=0
      cleanup() {
        if [ "$started" = 1 ]; then
          ${pkgs.systemd}/bin/systemctl stop radicle-node.service || echo "Failed to stop borrowed radicle-node" >&2
        fi
      }
      trap cleanup EXIT
      state=$(${pkgs.systemd}/bin/systemctl show --property=ActiveState --value radicle-node.service)
      case "$state" in
        active) ;;
        inactive|failed)
          started=1
          ${pkgs.systemd}/bin/systemctl start radicle-node.service
          ;;
        *) echo "Node is in transitional state $state; skipping" >&2; exit 1 ;;
      esac
      ${pkgs.util-linux}/bin/runuser -u mar -- ${pkgs.bash}/bin/bash -c '
        export RAD_HOME=/var/lib/radicle/
        shopt -s nullglob
        for repo in /cubchoo/radicle-proxied/*/*.git; do
          if [ -d "$repo" ]; then
            echo "Syncing $repo..."
            cd "$repo"
            ${pkgs.radicle-node}/bin/rad sync --fetch || true
            ${pkgs.git}/bin/git fetch rad "+refs/heads/*:refs/heads/*" || true
          fi
        done
      '
    '';
  };

  systemd.timers.rad-proxy-sync = {
    description = "Timer for auto-fetching Radicle proxied repositories";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5m";
      OnUnitActiveSec = "10m";
      Unit = "rad-proxy-sync.service";
    };
  };
}
