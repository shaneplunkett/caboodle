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
                expr = ''sum by (host) (rate(node_cpu_seconds_total{host="mini",mode!="idle"}[15m])) > 0.9'';
                for = "6h";
                labels.severity = "warning";
                annotations = {
                  summary = "{{ $labels.host }} has kept {{ $value | printf \"%.1f\" }} cores busy for 6 hours without a break";
                  condition = "More than 0.9 of a core busy, without a break, for 6h";
                  description = "Something on the mini is probably stuck in a loop. Builds and agents come and go, and in the 30 days before this alert existed they never kept a core busy for 6 hours. The check lists the busiest processes, and the stuck one is near the top with hours in its `TIME` column. If that's a long build or an agent still working, leave it. If it's `syspolicyd`, restart the mini: that's the macOS service that approves programs before they run, and while it's stuck Nix's programs won't start, `sudo` hangs, and deploys and Mac builds fail. The login screen can hang too, so it may take holding the power button. `docs/mini/README.md` has the story.";
                  check = "ssh {{ $labels.host }} '/bin/ps -Ao pid,pcpu,time,command -r | /usr/bin/head'";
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
