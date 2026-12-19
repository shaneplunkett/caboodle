{ pkgs, ... }:
let
  links = import ../grafana/links.nix;
in
{
  services.prometheus.ruleFiles = [
    (pkgs.writeText "mini.rules.json" (
      builtins.toJSON {
        groups = [
          {
            name = "mini";
            rules = [
              {
                alert = "MiniStuckBusy";
                expr = ''sum by (host) (rate(node_cpu_seconds_total{host="mini",mode!="idle"}[5m])) > 0.9'';
                for = "30m";
                labels.severity = "warning";
                annotations = {
                  summary = "{{ $labels.host }} has stayed busy for 30 minutes ({{ $value | printf \"%.1f\" }} cores now)";
                  condition = "Five-minute average above 0.9 busy cores for 30m";
                  description = "Check the busiest processes. A long build or an agent may still be working. If `syspolicyd` stays near 200% CPU and new programs hang, don't deploy. Capture the live log before restarting the mini. See `docs/mini/README.md` for the checks and recovery steps.";
                  check = "ssh {{ $labels.host }} '/bin/ps -Ao pid,pcpu,time,comm -r | /usr/bin/head'";
                  dashboard = links.hostHealth "{{ $labels.host }}";
                };
              }
            ];
          }
        ];
      }
    ))
  ];
}
