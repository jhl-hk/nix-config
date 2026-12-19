{...}:
#############################################################
#
#  HomePod AirPlay 2 streaming through nyxr
#
#  nyxr comes from the distro's nyx-refrain package.
#  Consumer: jhlsTokyoDesktop.
#
#############################################################
{
  # nyxr captures system audio from its own PipeWire sink, which asks for a
  # 480-frame quantum. A stream with a lower latency lowers the graph quantum;
  # each switch drops frames in nyxr's capture, heard as clicks on the HomePod.
  # Forcing the quantum on nyxr's sink fixes it for that graph only; other
  # outputs keep their own latency.
  xdg.configFile."pipewire/pipewire.conf.d/10-homepod-quantum.conf".text = ''
    node.rules = [
      {
        matches = [ { node.name = "nyx_refrain_airplay" } ]
        actions = { update-props = { node.force-quantum = 512 } }
      }
    ]
  '';

  systemd.user.services.homepod = {
    Unit = {
      Description = "HomePod AirPlay 2 Streaming";
      Wants = ["wireplumber.service"];
      After = ["pipewire.service" "pipewire-pulse.service" "wireplumber.service"];
    };
    Service = {
      Type = "simple";
      ExecStart = "/usr/bin/nyxr stream --target 192.168.2.237 --audible --ap2-sync-latency-ms 500";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = ["default.target"];
  };
}
