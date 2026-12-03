{
  lib,
  makeFontsConf,
  nanum,
  pkgs,
  source,
  withNvidiaGLWorkaround ? false,
}: let
  src = pkgs.fetchurl {
    inherit (source) url;
    hash = source.sha256;
  };
  pname = "elegoo-slicer";
  inherit (source) version;

  appimageContents = pkgs.appimageTools.extract {inherit pname version src;};

  # Workaround for crash due to missing font
  # https://github.com/OrcaSlicer/OrcaSlicer/issues/11641
  fontsConf = makeFontsConf {
    fontDirectories = [nanum];
    impureFontDirectories = [];
    includes = [];
  };

  gstGoodGtk = pkgs.gst_all_1.gst-plugins-good.override {
    gtkSupport = true;
  };
  gstPluginPackages = with pkgs.gst_all_1; [
    gst-plugins-base
    gstGoodGtk
    gst-plugins-bad
  ];
  gstPluginPath = lib.makeSearchPath "lib/gstreamer-1.0" gstPluginPackages;
in
  pkgs.appimageTools.wrapType2 {
    inherit pname version src;

    extraPkgs = pkgs:
      with pkgs;
        map lib.getLib [
          zstd
          libmspack
          libsoup_3
          webkitgtk_4_1
          glib-networking
          gst_all_1.gstreamer
          gst_all_1.gst-plugins-base
          gstGoodGtk
          gst_all_1.gst-plugins-bad
        ];

    profile = ''
      export LD_LIBRARY_PATH=/usr/lib64:/usr/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
      export FONTCONFIG_FILE=${fontsConf}
      export WEBKIT_DISABLE_COMPOSITING_MODE=1
      export GST_PLUGIN_SYSTEM_PATH_1_0="${gstPluginPath}''${GST_PLUGIN_SYSTEM_PATH_1_0:+:$GST_PLUGIN_SYSTEM_PATH_1_0}"
      export GIO_EXTRA_MODULES="${pkgs.glib-networking}/lib/gio/modules''${GIO_EXTRA_MODULES:+:$GIO_EXTRA_MODULES}"
      ${lib.optionalString withNvidiaGLWorkaround ''
        export __GLX_VENDOR_LIBRARY_NAME=mesa
        export __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json
        export MESA_LOADER_DRIVER_OVERRIDE=zink
        export GALLIUM_DRIVER=zink
        export WEBKIT_DISABLE_DMABUF_RENDERER=1
      ''}
    '';

    extraInstallCommands = ''
      install -Dm444 ${appimageContents}/com.orcaslicer.ElegooSlicer.desktop $out/share/applications/elegoo-slicer.desktop
      install -Dm444 ${appimageContents}/usr/share/icons/hicolor/192x192/apps/ElegooSlicer.png \
        $out/share/icons/hicolor/192x192/apps/ElegooSlicer.png
      substituteInPlace $out/share/applications/elegoo-slicer.desktop \
        --replace-fail 'Exec=AppRun %F' 'Exec=elegoo-slicer %F'
    '';

    meta = {
      description = "G-code generator for ELEGOO 3D printers (OrcaSlicer fork)";
      homepage = "https://github.com/elegooofficial/ElegooSlicer";
      license = lib.licenses.agpl3Only;
      mainProgram = "elegoo-slicer";
      platforms = ["x86_64-linux"];
    };
  }
