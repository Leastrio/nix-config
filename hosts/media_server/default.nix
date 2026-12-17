{lib, ...}: let
  mediaDir = "/srv/media";
  lan = "192.168.5.0/24";
in {
  imports = [
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) ["unrar"];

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

  systemd.tmpfiles.rules = [
    "d ${mediaDir}              2775 root media - -"
    "d ${mediaDir}/movies       2775 root media - -"
    "d ${mediaDir}/tv           2775 root media - -"
    "d ${mediaDir}/downloads    2775 root media - -"
  ];

  systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
  systemd.services.sonarr.serviceConfig.UMask = lib.mkForce "0002";
  systemd.services.bazarr.serviceConfig.UMask = "0002";
  systemd.services.sabnzbd.serviceConfig.UMask = "0002";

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
    secretFiles = ["/var/lib/secrets/sabnzbd.ini"];
    settings = {
      misc = {
        bandwidth_max = "100MB/s";
        cache_limit = "1GB";
        download_dir = "${mediaDir}/downloads/incomplete";
        complete_dir = "${mediaDir}/downloads/complete";
      };
      servers."newshosting" = {
        required = true;
        displayname = "Newshosting";
        name = "Newshosting";
        host = "news.newshosting.com";
        port = 563;
        ssl = true;
        connections = 30;
      };
    };
  };

  networking.firewall.extraInputRules = ''
    ip saddr ${lan} tcp dport { 6767, 7878, 8080, 8989, 9696 } accept
  '';

  system.stateVersion = "26.11";
}
