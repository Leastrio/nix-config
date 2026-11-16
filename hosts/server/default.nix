{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "nixos-server";
  networking.networkmanager.enable = true;

  time.timeZone = "America/Denver";

  nix.settings.experimental-features = ["nix-command" "flakes"];
  nix.settings.trusted-users = ["jacob"];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.settings.auto-optimise-store = true;

  virtualisation.docker = {
    enable = true;
    daemon.settings = {
      log-driver = "json-file";

      log-opts = {
        max-size = "10m";
        max-file = "3";
      };
    };
  };

  users.users.jacob = {
    isNormalUser = true;
    extraGroups = ["wheel" "docker"];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLvImvMZ1ovetjiDto2nWpY5zz4S1haGf5WFrqtg1l+ jacob@nixos"
    ];
    packages = with pkgs; [
      tree
    ];
  };

  environment.systemPackages = with pkgs; [
    vim
    git
    ghostty.terminfo
  ];

  programs.fish.enable = true;

  fileSystems."/mnt/nas" = {
    device = "192.168.5.162:/volume1/Jacob/AGP-BACKUP";
    fsType = "nfs";
    options = ["x-systemd.automount" "noatime"];
  };

  systemd.timers."agp-backup" = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "5m";
      OnUnitActiveSec = "24h";
      Unit = "agp-backup.service";
    };
  };

  systemd.services."agp-backup" = {
    path = [pkgs.docker];
    script = ''
      BACKUP_DIR=/mnt/nas
      TIMESTAMP=$(date +"%F_%T")
      BACKUP_FILE=$BACKUP_DIR/backup_$TIMESTAMP.sql

      docker compose -p anti-ghost-ping exec -T database pg_dump -U agp agp > $BACKUP_FILE
      find $BACKUP_DIR -type f -name "backup_*.sql" -mtime +7 -exec rm {} \;
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  networking.firewall.allowedTCPPorts = [22];

  system.stateVersion = "24.11"; # Did you read the comment?
}
