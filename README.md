# fs-icon

A nix-darwin module for setting custom file extension icons via a generated macOS application bundle.

## How it works

This module generates a macOS `.app` bundle that acts as a file type handler. When you associate file types with this app, macOS displays the custom icons you've configured. The app itself doesn't actually open files - it's purely for icon display.

## Installation

### Using Flakes

Add this to your `flake.nix`:

```nix
{
  inputs = {
    fs-icon.url = "github:tnixc/fs-icon";
  };

  outputs = { self, nixpkgs, darwin, fs-icon }: {
    darwinConfigurations.yourHostname = darwin.lib.darwinSystem {
      modules = [
        fs-icon.darwinModules.default
        ./configuration.nix
      ];
    };
  };
}
```


## Configuration

Add to your `configuration.nix` or darwin configuration:

```nix
{ pkgs, ... }:

{
  environment.fileExtensionIcons = {
    enable = true;

    # Optional: customize app name and bundle ID
    appName = "fsicon";
    bundleId = "com.local.fsicon";

    fileTypes = [
      {
        extension = "nix";
        description = "Nix File";
        icon = ./icons/nix.icns;
        conformsTo = [ "public.plain-text" "public.source-code" ];
      }
      {
        extension = "md";
        description = "Markdown File";
        icon = ./icons/markdown.icns;
        conformsTo = [ "public.plain-text" ];
      }
      {
        extension = "json";
        description = "JSON File";
        icon = ./icons/json.icns;
        conformsTo = [ "public.text" ];
      }
    ];
  };
}
```
