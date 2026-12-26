{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  imagemagick,
  cmake,
  pkg-config,
  perl,
  gitMinimal,
  zstd,
  aws-lc,
  ffmpeg,
  alsa-utils,
  fontconfig,
  glib,
  gsettings-desktop-schemas,
  libglvnd,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxinerama,
  libxkbcommon,
  libxrandr,
  libxxf86vm,
  pulseaudio,
  systemd,
  vulkan-loader,
  wayland,
  xdg-utils,
  versionCheckHook,
}:

let
  # winit, glutin and wgpu load the windowing, GL/EGL and Vulkan libraries with dlopen.
  # The store has no ldconfig cache, so the loader learns about them from the program's
  # RUNPATH.
  dlopenLibs = [
    libglvnd
    libx11
    libxcb
    libxcursor
    libxi
    libxinerama
    libxkbcommon
    libxrandr
    libxxf86vm
    wayland
    vulkan-loader
  ];

  # Programs the app runs on Linux: fc-match (fonts), gsettings (icon theme and dark mode),
  # xdg-open/xdg-mime (opening and registering files), gio (Trash), systemctl (shut down,
  # suspend when downloads finish), ffmpeg (merging the video qualities a site splits and
  # making MP3/Opus/FLAC; on Linux the app installs yt-dlp itself but not ffmpeg), paplay/aplay
  # (Options → Sounds).
  runtimeTools = [
    fontconfig
    glib
    xdg-utils
    systemd
    ffmpeg
    pulseaudio
    alsa-utils
  ];
in
rustPlatform.buildRustPackage {
  pname = "misterdownloadmanager";
  version = "0.6.1";

  src = fetchFromGitHub {
    owner = "anefzaoui";
    repo = "misterdownloadmanager";
    rev = "1783656c2da093d0f402bed3969c61a1152c1b0f";
    hash = "sha256-Gkg4uNnQ7q0V7jtV/kG6fTowvBcS9koZmLYXpM/1bWM=";
  };

  # The workspace's git dependencies, keyed by package name-version as importCargoLock
  # expects; all crates from one repository share that repository's tree hash.
  cargoLock = {
    lockFile = ./Cargo.lock;
    outputHashes = {
      "accesskit-0.25.2" = "sha256-4uyNCsloL3UJuRDDWg/JX3JaA7xkOmEEemowGxvLx7U=";
      "accesskit_android-0.9.1" = "sha256-4uyNCsloL3UJuRDDWg/JX3JaA7xkOmEEemowGxvLx7U=";
      "accesskit_consumer-0.39.2" = "sha256-4uyNCsloL3UJuRDDWg/JX3JaA7xkOmEEemowGxvLx7U=";
      "craft-atomic-0.1.0" = "sha256-5+3SXAbiqbl0iS0QR+Fv/Cmpz8/pcGfwZqXTTlHNgTE=";
      "craft-i18n-0.1.0" = "sha256-5+3SXAbiqbl0iS0QR+Fv/Cmpz8/pcGfwZqXTTlHNgTE=";
      "ecolor-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "eframe-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui-wgpu-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui-winit-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui_extras-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui_glow-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "egui_system_font_provider-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "emath-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "epaint-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "epaint_default_fonts-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "librqbit-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-bencode-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-buffers-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-clone-to-owned-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-core-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-dht-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-lsd-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-peer-protocol-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-sha1-wrapper-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-tracker-comms-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-upnp-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-utp-0.7.0" = "sha256-hIYHHQTanM5RpFI+xjQ9nnKLK1pliIf9cVUAQGM+VAU=";
      "naga-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "naga-types-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-core-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-core-deps-apple-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-core-deps-windows-linux-android-30.0.1" =
        "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-hal-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-naga-bridge-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "wgpu-types-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "windows-link-0.101.0" = "sha256-lKLjHLjTFy971w1AEj6Md/BU3O9Ob8H3zmQASdk2qRg=";
      "windows-link-0.2.1" = "sha256-vljURt8SiqTvfOJYMgr9zWSBfNAcmFLHP1YNmFYBti4=";
      "winit-0.30.13" = "sha256-HLWnX1Ny+DpW/Np6Q7h4FU7vS1nWVzr5nle3JAsVnnQ=";
    };
  };

  # The workspace also holds the lab server, benchmarks and examples; only the four programs
  # upstream ships (tools/installer/build-linux.sh) are built and installed.
  cargoBuildFlags = [
    "-p"
    "mdm-app"
    "-p"
    "mdm-nmhost"
    "-p"
    "mdm-cli"
    "-p"
    "mdm-mcp"
  ];

  nativeBuildInputs = [
    cmake
    pkg-config
    makeWrapper
    copyDesktopItems
    imagemagick
    # 0.6.x builds BoringSSL and generates its bindings.
    rustPlatform.bindgenHook
    perl
    gitMinimal
  ];

  # cargoSetupHook selects the system TLS and compression libraries.
  buildInputs = [
    aws-lc
    zstd
  ];

  postPatch = ''
    # A Nix store copy is updated by Nix, never by MDM's in-place updater.
    substituteInPlace crates/tools/src/update.rs \
      --replace-fail '        let dir = exe.parent().unwrap_or(Path::new("."));' \
        '        // Modified by misterdm-nix (2026-12-25): Nix store copies are updated by Nix.
        if exe.starts_with("/nix/store/") {
            return Install::System;
        }
        let dir = exe.parent().unwrap_or(Path::new("."));'

    # Start with the session through the wrapper, so autostart gets its environment.
    substituteInPlace crates/app/src/unix.rs \
      --replace-fail '    std::env::var_os("APPIMAGE")
            .map(PathBuf::from)
            .or_else(|| std::env::current_exe().ok().map(present))' \
        '    // Modified by misterdm-nix (2026-12-25): prefer the wrapper since it sets MDM_PROGRAM.
        std::env::var_os("MDM_PROGRAM")
            .map(PathBuf::from)
            .or_else(|| std::env::var_os("APPIMAGE").map(PathBuf::from))
            .or_else(|| std::env::current_exe().ok().map(present))'
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "misterdownloadmanager";
      desktopName = "Mister Download Manager";
      comment = "Download manager";
      exec = "misterdownloadmanager %U";
      icon = "misterdownloadmanager";
      categories = [
        "Network"
        "FileTransfer"
      ];
      mimeTypes = [
        "x-scheme-handler/magnet"
        "application/x-bittorrent"
      ];
    })
  ];

  postInstall = ''
    # Upstream's build-linux.sh resizes this 1254 px artwork for hicolor.
    install -Dm644 "art/Mister Download Manager.png" "$TMPDIR/mdm-icon.png"
    install -d $out/share/icons/hicolor/256x256/apps
    magick "$TMPDIR/mdm-icon.png" -resize 256x256 \
      $out/share/icons/hicolor/256x256/apps/misterdownloadmanager.png

    install -Dm644 LICENSE ATTRIBUTION.md -t $out/share/doc/misterdownloadmanager

    wrapProgram $out/bin/misterdownloadmanager \
      --set MDM_PROGRAM $out/bin/misterdownloadmanager \
      --suffix PATH : ${lib.makeBinPath runtimeTools} \
      --suffix XDG_DATA_DIRS : ${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}
  '';

  # postFixup runs after fixupPhase pruned nothing (there is no DT_NEEDED for these). The
  # wrapper renamed the program; the loader reads the RUNPATH from the real binary.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath dlopenLibs} $out/bin/.misterdownloadmanager-wrapped
  '';

  # Upstream's tests start a lab HTTP/FTP server and exercise the GUI's command line; they are
  # not part of a package build. The flake's checks run the installed programs instead.
  doCheck = false;

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgram = "${placeholder "out"}/bin/misterdownloadmanager-cli";

  meta = {
    description = "Download manager with torrents, video downloads and browser integration";
    homepage = "https://misterdownloadmanager.com";
    changelog = "https://github.com/anefzaoui/misterdownloadmanager/blob/v0.6.1/CHANGELOG.md";
    license = lib.licenses.gpl3Plus;
    mainProgram = "misterdownloadmanager";
    platforms = [ "x86_64-linux" ];
  };
}
