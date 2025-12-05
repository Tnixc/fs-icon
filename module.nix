{
  lib,
  config,
  pkgs,
  ...
}: let
  cfg = config.environment.fileExtensionIcons;
  inherit (lib) mkEnableOption mkIf mkOption types mkMerge concatMapStringsSep;

  mkUtType = ext: "${cfg.bundleId}.${ext}";

  generateInfoPlist = fileTypes: bundleId: appName: ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
      <key>CFBundleExecutable</key>
      <string>${appName}</string>
      <key>CFBundleIdentifier</key>
      <string>${bundleId}</string>
      <key>CFBundleInfoDictionaryVersion</key>
      <string>6.0</string>
      <key>CFBundleName</key>
      <string>${appName}</string>
      <key>CFBundlePackageType</key>
      <string>APPL</string>
      <key>CFBundleShortVersionString</key>
      <string>1.0</string>
      <key>LSUIElement</key>
      <true/>
      <key>UTExportedTypeDeclarations</key>
      <array>
    ${concatMapStringsSep "\n" (ft: ''
          <dict>
            <key>UTTypeIdentifier</key>
            <string>${mkUtType ft.extension}</string>
            <key>UTTypeDescription</key>
            <string>${ft.description}</string>
            <key>UTTypeConformsTo</key>
            <array>
      ${concatMapStringsSep "\n" (ct: "        <string>${ct}</string>") ft.conformsTo}
            </array>
            <key>UTTypeTagSpecification</key>
            <dict>
              <key>public.filename-extension</key>
              <array>
                <string>${ft.extension}</string>
              </array>
            </dict>
            <key>UTTypeIconFile</key>
            <string>${ft.extension}</string>
          </dict>'')
    fileTypes}
      </array>
      <key>CFBundleDocumentTypes</key>
      <array>
    ${concatMapStringsSep "\n" (ft: ''
      <dict>
        <key>CFBundleTypeIconFile</key>
        <string>${ft.extension}</string>
        <key>CFBundleTypeName</key>
        <string>${ft.description}</string>
        <key>LSHandlerRank</key>
        <string>${ft.handlerRank}</string>
        <key>LSItemContentTypes</key>
        <array>
          <string>${mkUtType ft.extension}</string>
        </array>
        <key>CFBundleTypeRole</key>
        <string>${ft.role}</string>
      </dict>'')
    fileTypes}
      </array>
    </dict>
    </plist>
  '';

  fsiconApp = pkgs.stdenv.mkDerivation {
    name = cfg.appName;
    buildCommand = ''
      mkdir -p "$out/Applications/${cfg.appName}.app/Contents/"{MacOS,Resources}

      cat > "$out/Applications/${cfg.appName}.app/Contents/MacOS/${cfg.appName}" <<'SCRIPT'
      #!/bin/bash
      exit 0

      SCRIPT
        chmod +x "$out/Applications/${cfg.appName}.app/Contents/MacOS/${cfg.appName}"

        cat > "$out/Applications/${cfg.appName}.app/Contents/Info.plist" <<'PLIST'
        ${generateInfoPlist cfg.fileTypes cfg.bundleId cfg.appName}
      PLIST

      ${concatMapStringsSep "\n" (ft: ''cp ${ft.icon} "$out/Applications/${cfg.appName}.app/Contents/Resources/${ft.extension}.icns" '')
        cfg.fileTypes}

      echo -n "APPL????" > "$out/Applications/${cfg.appName}.app/Contents/PkgInfo"
    '';
  };
in {
  options.environment.fileExtensionIcons = {
    enable = mkEnableOption "file extension icon customization via app bundle";

    appName = mkOption {
      type = types.str;
      default = "fsicon";
      description = "Name of the generated application";
    };

    bundleId = mkOption {
      type = types.str;
      default = "com.local.fsicon";
      description = "Bundle identifier for the application (also used as UTType prefix)";
    };

    fileTypes = mkOption {
      type = types.listOf (types.submodule {
        options = {
          extension = mkOption {
            type = types.str;
            description = "File extension (without dot)";
            example = "nix";
          };

          description = mkOption {
            type = types.str;
            default = "";
            description = "Human-readable description of the file type";
            example = "Nix File";
          };

          icon = mkOption {
            type = types.path;
            description = "Path to the .icns icon file";
          };

          conformsTo = mkOption {
            type = types.listOf types.str;
            default = ["public.data"];
            description = "List of UTIs this type conforms to";
            example = ["public.plain-text" "public.source-code"];
          };

          handlerRank = mkOption {
            type = types.enum ["Owner" "Default" "Alternate"];
            default = "Owner";
            description = "Handler rank for this file type";
          };

          role = mkOption {
            type = types.enum ["Viewer" "Editor" "None"];
            default = "Viewer";
            description = "Role of the application for this file type";
          };
        };
      });
      default = [];
      description = "List of file types to configure";
    };
  };

  config = mkMerge [
    (mkIf cfg.enable {
      environment.systemPackages = [fsiconApp];

      system.activationScripts.postActivation.text = ''
        echo "Registering ${cfg.appName}.app with Launch Services..."
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Nix Apps/${cfg.appName}.app" 2>&1 || true
        echo "Done! Set file associations using Finder's 'Get Info' panel."
      '';
    })
  ];
}
