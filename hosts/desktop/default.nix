{
  inputs,
  lib,
  config,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./microphone.nix
    ./headphone-eq.nix
  ];

  boot = {
    loader.systemd-boot = {
      enable = true;
      configurationLimit = 3;
      extraInstallCommands = ''
        grep=${pkgs.gnugrep}/bin/grep
        cut=${pkgs.coreutils}/bin/cut
        rm=${pkgs.coreutils}/bin/rm
        mv=${pkgs.coreutils}/bin/mv

        # Sign normal kernels with your own Secure Boot key.
        # Skip the CachyOS EAC kernel: it must keep only CachyOS's signature.
        key=/etc/secureboot/keys/db/db.key
        cert=/etc/secureboot/keys/db/db.pem
        for f in /boot/EFI/nixos/*-bzImage.efi; do
          case "$f" in *cachyos-eac*) continue ;; esac
          if ! ${pkgs.sbsigntool}/bin/sbverify --cert "$cert" "$f" >/dev/null 2>&1; then
            ${pkgs.sbsigntool}/bin/sbsign --key "$key" --cert "$cert" --output "$f.signed" "$f"
            $mv "$f.signed" "$f"
          fi
        done

        # Keep only the newest generation's fortnite entry.
        latest=0
        for e in /boot/loader/entries/nixos-*.conf; do
          $grep -q '(fortnite)' "$e" || continue
          g=$($grep '^version ' "$e" | $cut -d' ' -f2)
          [ "$g" -gt "$latest" ] && latest=$g
        done
        for e in /boot/loader/entries/nixos-*.conf; do
          $grep -q '(fortnite)' "$e" || continue
          $grep -qx "version $latest" "$e" || $rm "$e"
        done
      '';
    };
    initrd.kernelModules = ["amdgpu"];
    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
  };

  cachyos-eac.enableBootloader = true;
  specialisation.fortnite.configuration = {
    cachyos-eac.enable = true;
    services.epic-eac.enable = true;
  };

  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [8080 4000 57621];
    allowedUDPPorts = [51820 5353];
  };

  time.timeZone = "America/Denver";

  nix = {
    registry = lib.mapAttrs (_: value: {flake = value;}) inputs;
    nixPath = lib.mapAttrsToList (key: value: "${key}=${value.to.path}") config.nix.registry;
    settings = {
      experimental-features = ["nix-command" "flakes"];
      auto-optimise-store = true;
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  virtualisation.docker.enable = true;

  users.users.jacob = {
    initialPassword = "meow";
    isNormalUser = true;
    home = "/home/jacob";
    extraGroups = ["wheel" "networkmanager" "wireshark" "docker" "dialout" "video" "render"];
    shell = pkgs.fish;
  };

  programs.fish.enable = true;

  boot.kernelParams = [
    "video=DP-1:2560x1440@170"
    "video=HDMI-A-1:2560x1440@59"
    "video=DP-2:2560x1600@120"
  ];

  zramSwap.enable = true;

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
    withUWSM = false;

    package = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland;
    portalPackage = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-hyprland;
  };

  programs.niri.enable = true;
  programs.mango.enable = true;

  services.displayManager.sessionPackages = [pkgs.river];

  security.polkit.enable = true;

  fileSystems."/data" = {
    device = "/dev/disk/by-uuid/8458a125-3b00-4baa-ac24-d45b68644929";
    fsType = "ext4";
  };

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];
  };

  services.upower.enable = true;

  services.udev.extraRules = ''
    KERNEL=="hidraw*", ATTRS{idVendor}=="fc32", ATTRS{idProduct}=="0287", TAG+="uaccess"
  '';

  services.bootvine.enable = true;

  services.displayManager.ly = {
    enable = true;
    settings = {
      animation = "colormix";
      bigclock = "en";
      bigclock_12hr = true;
      brightness_down_key = "null";
      brightness_up_key = "null";
      hide_version_string = true;
      default_input = "password";
      waylandsessions = "${config.services.displayManager.sessionData.desktops}/share/wayland-sessions";
      xsessions = "${config.services.displayManager.sessionData.desktops}/share/xsessions";
      xinitrc = "null";
      restart_cmd = "/run/current-system/sw/bin/systemctl reboot";
      shutdown_cmd = "/run/current-system/sw/bin/systemctl poweroff";
    };
  };

  services.gnome.gnome-keyring.enable = true;
  services.flatpak = {
    enable = true;
    packages = [
      "org.vinegarhq.Sober"
    ];
  };

  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };

  hardware.keyboard.qmk.enable = true;

  systemd.timers."backup-drive" = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "5m";
      OnUnitActiveSec = "120m";
      Unit = "backup-drive.service";
    };
  };
  systemd.services."backup-drive" = {
    unitConfig.RequiresMountsFor = "/data";
    path = [pkgs.rsync];
    script = ''
      nice -n 19 rsync \
        --archive \
        --hard-links \
        --acls \
        --xattrs \
        --sparse \
        --delete-excluded \
        --exclude={"/dev/*","/proc/*","/sys/*","/tmp/*","/run/*","/mnt/*","/media/*","/lost+found","/var/cache/*","/var/tmp/*"} \
        --exclude '/data' \
        --exclude '/home/*/.cache' \
        --exclude '/home/*/.local/share/Trash' \
        --exclude '/nix' \
        / \
        /data/backup
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };
  };

  documentation.dev.enable = true;

  environment = {
    systemPackages = with pkgs; [
      river
      git
      epic-games-launcher
      kdePackages.polkit-kde-agent-1
      man-pages
      man-pages-posix
    ];
    sessionVariables.NIXOS_OZONE_WL = "1";
    variables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
  };

  fonts.enableDefaultPackages = true;
  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.fira-code
    nerd-fonts.droid-sans-mono
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
    mplus-outline-fonts.githubRelease
    dina-font
    proggyfonts
  ];

  system.stateVersion = "23.05"; # Did you read the comment?
}
