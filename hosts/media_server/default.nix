{
  lib,
  pkgs,
  ...
}: let
  mediaDir = "/srv/media";
  lan = "192.168.5.0/24";
in {
  imports = [
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) ["unrar"];
  nix.settings.experimental-features = ["nix-command" "flakes"];
  nix.settings.trusted-users = ["jacob"];

  networking.hostName = "media-server";
  time.timeZone = "America/Denver";

  users.groups.media = {};

  users.users.jacob = {
    isNormalUser = true;
    extraGroups = ["wheel" "media"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLvImvMZ1ovetjiDto2nWpY5zz4S1haGf5WFrqtg1l+ jacob@nixos"
    ];
  };

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
  };

  systemd.tmpfiles.rules = [
    "d ${mediaDir}              2775 root media - -"
    "d ${mediaDir}/movies       2775 root media - -"
    "d ${mediaDir}/tv           2775 root media - -"
    "d ${mediaDir}/anime        2775 root media - -"
    "d ${mediaDir}/downloads    2775 root media - -"
    "d ${mediaDir}/downloads/incomplete       2775 root media - -"
    "d ${mediaDir}/downloads/complete         2775 root media - -"
    "d ${mediaDir}/downloads/complete/tv      2775 root media - -"
    "d ${mediaDir}/downloads/complete/movies  2775 root media - -"
  ];

  systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
  systemd.services.sonarr.serviceConfig.UMask = lib.mkForce "0002";
  systemd.services.bazarr.serviceConfig.UMask = "0002";
  systemd.services.sabnzbd.serviceConfig.UMask = "0002";

  hardware.enableRedistributableFirmware = true;
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver
      intel-compute-runtime-legacy1
    ];
  };
  users.users.jellyfin.extraGroups = ["render" "video"];

  services.jellyfin = {
    enable = true;
    group = "media";
    openFirewall = true;
  };

  services.seerr = {
    enable = true;
    openFirewall = true;
  };

  services.radarr = {
    enable = true;
    group = "media";
  };

  services.sonarr = {
    enable = true;
    group = "media";
  };

  services.prowlarr.enable = true;

  services.bazarr = {
    enable = true;
    group = "media";
  };

  services.sabnzbd = {
    enable = true;
    group = "media";
    allowConfigWrite = true;
    settings.misc = {
      host = "0.0.0.0";
      cache_limit = "1GB";
      download_dir = "${mediaDir}/downloads/incomplete";
      complete_dir = "${mediaDir}/downloads/complete";
      permissions = "775";
    };
  };

  services.recyclarr = {
    enable = true;
    configuration = {
      radarr.movies = {
        base_url = "http://localhost:7878";
        api_key._secret = "/var/lib/secrets/radarr";
        quality_definition.type = "movie";
        quality_profiles = [
          {trash_id = "d1d67249d3890e49bc12e275d989a7e9";} # HD Bluray + WEB
          {trash_id = "64fb5f9858489bdac2af690e27c8f42f";} # UHD Bluray + WEB
          {trash_id = "722b624f9af1e492284c4bc842153a38";} # Anime
        ];
        custom_format_groups.add = [
          {trash_id = "f8bf8eab4617f12dfdbd16303d8da245";} # Golden Rule HD
          {trash_id = "ff204bbcecdd487d1cefcefdbf0c278d";} # Golden Rule UHD
          {trash_id = "a3ac6af01d78e4f21fcb75f601ac96df";} # Unwanted Formats
        ];
      };
      sonarr.tv = {
        base_url = "http://localhost:8989";
        api_key._secret = "/var/lib/secrets/sonarr";
        quality_definition.type = "series";
        quality_profiles = [
          {trash_id = "72dae194fc92bf828f32cde7744e51a1";} # WEB-1080p
          {trash_id = "d1498e7d189fbe6c7110ceaabb7473e6";} # WEB-2160p
          {trash_id = "20e0fc959f1f1704bed501f23bdae76f";} # Anime
        ];
        custom_format_groups.add = [
          {trash_id = "158188097a58d7687dee647e04af0da3";} # Golden Rule HD
          {trash_id = "e3f37512790f00d0e89e54fe5e790d1c";} # Golden Rule UHD
          {trash_id = "59c3af66780d08332fdc64e68297098f";} # Unwanted Formats
        ];
      };
    };
  };

  systemd.services.maintainerr = {
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    environment = {
      DATA_DIR = "/var/lib/maintainerr";
      TZ = "America/Denver";
      TELEMETRY = "off";
    };
    serviceConfig = {
      ExecStart = lib.getExe pkgs.maintainerr;
      DynamicUser = true;
      StateDirectory = "maintainerr";
      Restart = "on-failure";
    };
  };

  services.homepage-dashboard = {
    enable = true;
    allowedHosts = "192.168.5.189:8082";
    environmentFiles = ["/var/lib/secrets/homepage.env"];
    settings = {
      title = "Media Server";
      theme = "dark";
      statusStyle = "dot";
      layout = {
        Watch = {
          style = "row";
          columns = 3;
        };
        Library = {
          style = "row";
          columns = 3;
        };
        System = {
          style = "row";
          columns = 3;
        };
      };
    };
    widgets = [
      {
        resources = {
          cpu = true;
          memory = true;
          uptime = true;
          disk = "/";
        };
      }
      {
        datetime = {
          text_size = "xl";
          format = {
            timeStyle = "short";
            dateStyle = "short";
            hour12 = true;
          };
        };
      }
    ];
    services = let
      app = name: port: extra: {
        ${name} = {
          icon = "${lib.toLower name}.png";
          href = "http://192.168.5.189:${toString port}";
          siteMonitor = "http://localhost:${toString port}";
          widget =
            {
              type = lib.toLower name;
              url = "http://localhost:${toString port}";
              key = "{{HOMEPAGE_VAR_${lib.toUpper name}}}";
            }
            // extra;
        };
      };
    in [
      {
        Watch = [
          (app "Jellyfin" 8096 {
            version = 2;
            enableBlocks = true;
            enableUser = true;
            showEpisodeNumber = true;
          })
          (app "Jellystat" 3000 {days = 30;})
          (app "Seerr" 5055 {})
        ];
      }
      {
        Library = [
          (app "Radarr" 7878 {enableQueue = true;})
          (app "Sonarr" 8989 {enableQueue = true;})
          (app "Bazarr" 6767 {})
        ];
      }
      {
        System = [
          (app "SABnzbd" 8080 {})
          (app "Prowlarr" 9696 {})
          (app "Maintainerr" 6246 {})
        ];
      }
      {
        Upcoming = [
          {
            Calendar.widget = {
              type = "calendar";
              view = "agenda";
              maxEvents = 10;
              integrations = [
                {
                  type = "sonarr";
                  service_group = "Library";
                  service_name = "Sonarr";
                }
                {
                  type = "radarr";
                  service_group = "Library";
                  service_name = "Radarr";
                }
              ];
            };
          }
        ];
      }
    ];
  };

  services.jellystat = {
    enable = true;
    settings.TZ = "America/Denver";
    secretFiles.JWT_SECRET = "/var/lib/secrets/jellystat";
  };

  networking.nftables.enable = true;
  networking.firewall.extraInputRules = ''
    ip saddr ${lan} tcp dport { 3000, 6246, 6767, 7878, 8080, 8082, 8989, 9696 } accept
  '';

  system.stateVersion = "26.11";
}
