# What Wren may do here: come in through the tailnet, read the logs, and move
# Cubchoo forward to newer commits of these dotfiles. No other root.
{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  update = pkgs.writeShellApplication {
    name = "cubchoo-update";
    runtimeInputs = [
      pkgs.git
      pkgs.jq
      pkgs.util-linux
      pkgs.nixos-rebuild
      config.nix.package
    ];
    text = ''
      # Rebuilds Cubchoo from the newest commit on the forge. Only forward: the
      # commit that's running has to be an ancestor of the new one.
      repo=https://forge.strawmelonjuice.nl/strawmelonjuice/dotfiles.git
      history=/var/lib/cubchoo-update

      exec 9> /run/lock/cubchoo-update.lock
      flock -n 9 || { echo "an update is running already" >&2; exit 1; }

      now=$(jq -r '.configurationRevision // empty' < <(/run/current-system/sw/bin/nixos-version --json))
      if [ -z "$now" ]; then
        echo "Cubchoo runs something that was never committed. Mar has to rebuild it from a commit first." >&2
        exit 1
      fi

      [ -d "$history" ] || git init --quiet --bare "$history"
      git -C "$history" fetch --quiet "$repo" mistress
      new=$(git -C "$history" rev-parse FETCH_HEAD)

      if [ "$now" = "$new" ]; then
        echo "nothing newer than $now"
        exit 0
      fi
      if ! git -C "$history" merge-base --is-ancestor "$now" "$new"; then
        echo "$new doesn't come after $now, which is running. Not touching anything." >&2
        exit 1
      fi

      echo "from $now to $new:"
      git -C "$history" --no-pager log --format='  %h %s' "$now..$new"
      nixos-rebuild switch --flake "git+$repo?ref=mistress&rev=$new#Cubchoo"
    '';
  };
in
{
  # Which commit is running. Empty when it was built with uncommitted changes.
  system.configurationRevision = inputs.self.rev or null;

  # Tailscale's own ssh answers on port 22 for the tailnet, so Wren comes in
  # here. The firewall stays closed for it, only the tailnet gets through.
  services.openssh.extraConfig = "Port 2222";

  users.users.wren = {
    isNormalUser = true;
    extraGroups = [ "systemd-journal" ];
    openssh.authorizedKeys.keys = [
      "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAvv/pd2F2ZiUEYjALYb+5WTyKwIQ3PJHFXeSg9ieskXtTICTkxLh6XiO1fAWDd67fSNaozpMaCinxPIbmvckqFZRksB2SPjLE9cKjLEg9EMLXcMvaaiNZPkWNJ1/796H/e6lzl23HJMExC7Un5T7FOlwoRrok3ePHU3iFV29vqadxNMNlG3RWnd3II6+seiGCUT7q2Ml5CYbiS0tl6PWMAEmhvX9o5QJSSmPZtsJkhIhDHxX60Oipt6kyrbBit1O0GMOxvPAYIb26umgE+RdfiBV7fg9yq1KFpzERyxYqRyD5u6cjOZjzeT11/uUlISpTI+ne0sQCjq8v+WOJrv7Cc1FFRoIaodyU1QH6Hit8ZmY3zVn28ds1RPSm1N8CEdaaHwPLUtAogiXUdnpxwvhmUQ0qfPe9Hb8YF+C/B0Pj3B2I0kDGGf5ph9eRPzRTBScSOy1f5r8+zmT0hMVbUjU720izSmeoHev1DJ4/afCW8OWo3I+9V1Sugdh5VzuJvWnGtTNvNW4XpgVLhgjNc7fPeIuu481NuBExQwY9Zmcnkcc6MWSdiuO6StC5M49t2WjUQcLNSVXg19Ezis7blyFG1IJ00RhcKpdgoVA1FHjEbHZSD2awjYJ7bhyFYuwPCtTScxqAV34nCxS32HT4jFbk43cZyAj9Jm+dGLhO+RmI4tMGu/kiHDCwIRXPnHd9cPRujEaJCA0xeRAHsDsJQ1EWTKKLH4jYBPw1LrbKl3XvUjlXxt0mRPIFhnUYClYRysun1VRzEFWOfI/4yIYQPrm92LReEyjFpoqmG/0vz00F8VGw4AJd9+GM9sY0ZPdWR96SSEB6aLUGRPTZX0YIAw0h3un9Yycbk/I5oJh3/EkaxToGVZ1CzXyNPB07jFn1uLXKD2KHETl013++OfqPalB8pce8MRZaCLeyG0Udrz1kFDIM+k+LkS6dCXltNgmBk9IFbiKdd3XJGSjlKKpqp/S8DGPyRHg7ptsxMsN2xnhKfBfQ0MxhKoxyu7wetz8kRwG/zZXQRQ5yKBtBZDRdfnCBcA9vUosr2g2SL61wdb/oflEcERbO1rUByqMAy7VgEOzAhfbzJS52+TN0JHLnu+mWlvktx8RaRctpDl1+pXPznxlpCqrs2CBOfLrFNORbioueTW2QkD7VvCe812B/qb0OR+RXfVYOK0AmP6jrrrg5niLIbQOewh5KoDyPYYm+Cd/AwDpxQwXoSTg1w1DnjU3VwUqBomv8nn4MGekc1+j3CpkDSKy8p65PM0JoLj/snBzQ5di8uSfA9ezPRfZTclL+z1Ed9+VbA2RbH6jFJNsww0k5gN4DteNHaY9FRzw3enDXtAZgyR5k/SsT97HfGKcJuG4g7Z+73oiZpoZS7j/uZ3ns7CQ7+UTz60jgPx9tQQCai6wV+9Fyz53xVZ27a+B/p0fY6ld6C0+/nhSR57TcCjqVJBO77hjDIezqLFWFNjMSU3iNUDjZ8+4rp/bTE33wzTKFs1dcz7SP7GLAb/m7tmk2Nlet6SZPUrLgDzk6P0vqiGnTQJJKxq5sO7o4/NAOjf6ZKoH/iJ7e/YnZYmpxB6EO5JyJOAKGgaVjj0lF5tMRAh6Tgz75Ru2obWYaIZr/shTmtyXpSGbFTDdZI9VHcMUpif+abEpfMY68Prsrzu8jJoGZJg/3Bq+gfksUYvTj8mNoOtGr5UQaS6g2ED5mitWiXGMFLlRCOy27BYfZ8k94RidTY+3nD88lcJdmlcGih8I1nKNh2hynsvBAJp4GIa+H/KIlNFZeKZ4H0v/EfmKz wren@garmadon"
    ];
  };

  environment.systemPackages = [ update ];
  security.doas.extraRules = [
    {
      users = [ "wren" ];
      cmd = "/run/current-system/sw/bin/cubchoo-update";
      # Nothing after the command.
      args = [ ];
      noPass = true;
    }
  ];
}
