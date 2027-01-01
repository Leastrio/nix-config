{pkgs, ...}: let
  eqFile = pkgs.writeText "dt900prox.txt" ''
    Preamp: -4.5 dB
    Filter 1: ON LSC Fc 105 Hz Gain 5.7 dB Q 0.70
    Filter 2: ON PK Fc 94 Hz Gain -2.3 dB Q 0.22
    Filter 3: ON PK Fc 6103 Hz Gain -5.3 dB Q 1.81
    Filter 4: ON PK Fc 4103 Hz Gain 3.8 dB Q 4.69
    Filter 5: ON PK Fc 6339 Hz Gain 1.5 dB Q 0.18
    Filter 6: ON HSC Fc 10000 Hz Gain -1.2 dB Q 0.70
    Filter 7: ON PK Fc 2503 Hz Gain -0.8 dB Q 3.03
    Filter 8: ON PK Fc 59 Hz Gain -0.3 dB Q 1.39
    Filter 9: ON PK Fc 82 Hz Gain 0.7 dB Q 3.97
    Filter 10: ON PK Fc 2966 Hz Gain 1.0 dB Q 6.00
  '';
in {
  services.pipewire.extraConfig.pipewire."98-headphone-eq" = {
    "context.modules" = [
      {
        name = "libpipewire-module-filter-chain";
        args = {
          "node.description" = "DT 900 Pro X (EQ)";
          "media.name" = "DT 900 Pro X (EQ)";
          "filter.graph" = {
            nodes = [
              {
                type = "builtin";
                name = "eq";
                label = "param_eq";
                config.filename = "${eqFile}";
              }
            ];
            inputs = ["eq:In 1" "eq:In 2"];
            outputs = ["eq:Out 1" "eq:Out 2"];
          };
          "audio.channels" = 2;
          "audio.position" = ["FL" "FR"];
          "capture.props" = {
            "node.name" = "headphone_eq";
            "media.class" = "Audio/Sink";
          };
          "playback.props" = {
            "node.name" = "headphone_eq_output";
            "node.passive" = true;
            "target.object" = "alsa_output.usb-Focusrite_Scarlett_Solo_USB_Y7PM6NJ9B82343-00.HiFi__Line__sink";
          };
        };
      }
    ];
  };
}
