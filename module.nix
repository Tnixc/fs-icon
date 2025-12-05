{
  lib,
  config,
  pkgs,
  ...
}: let
  cfg = config.environment.fileExtensionIcons;
  inherit (lib) mkEnableOption mkIf mkOption types mkMerge concatMapStringsSep;

  # Material icon preset
  materialPreset = import ./material-preset.nix;

  # Determine which file types to use based on preset
  activeFileTypes =
    if cfg.preset == "material"
    then materialPreset ++ cfg.fileTypes
    else cfg.fileTypes;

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
    </dict>'') fileTypes}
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
      <string>Owner</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>${mkUtType ft.extension}</string>
      </array>
      <key>CFBundleTypeRole</key>
      <string>Viewer</string>
    </dict>'') fileTypes}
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
${generateInfoPlist activeFileTypes cfg.bundleId cfg.appName}
PLIST

      ${concatMapStringsSep "\n" (ft: ''cp ${ft.icon} "$out/Applications/${cfg.appName}.app/Contents/Resources/${ft.extension}.icns"'') activeFileTypes}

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

    preset = mkOption {
      type = types.nullOr (types.enum ["material"]);
      default = null;
      description = ''
        Icon preset to use. Available presets:
        - "material": Material Design icon theme with support for common file types
        - null: No preset (use custom fileTypes only)
      '';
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
        };
      });
      default = [];
      description = "List of file types to configure (merged with preset if set)";
    };
  };

  config = mkMerge [
    (mkIf cfg.enable {
      environment.systemPackages = [fsiconApp pkgs.duti];

      system.activationScripts.postActivation.text = ''

        echo "Setting ${cfg.appName}.app as default handler for configured file types..."
        ${concatMapStringsSep "\n" (ft: ''${pkgs.duti}/bin/duti -s ${cfg.bundleId} ${ft.extension} all 2>/dev/null || true'') activeFileTypes}

        echo "Registering ${cfg.appName}.app with Launch Services..."
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Nix Apps/${cfg.appName}.app" 2>&1 || true

        echo "Done!"
      '';
    })
  ];
}
