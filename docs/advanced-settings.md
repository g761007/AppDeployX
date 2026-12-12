# Advanced settings

Settings without a window. Most people never need these. Back to the [README](../README.md).

## ios-deploy (iOS 16 and earlier)

Trident installs with Apple's `xcrun devicectl`, which comes with Xcode. For devices devicectl can't install on (iOS 16 and earlier), install `ios-deploy`. It works over USB only.

```bash
brew install ios-deploy
```

Trident looks for it at `/opt/homebrew/bin/ios-deploy` and `/usr/local/bin/ios-deploy`.

## Force one install tool

For testing. After changing it, press Refresh (⇧⌘R).

Use ios-deploy for every device:

```bash
defaults write io.github.g761007.trident-ios ForceBackend ios-deploy
```

Use devicectl for every device:

```bash
defaults write io.github.g761007.trident-ios ForceBackend devicectl
```

Go back to choosing the tool automatically:

```bash
defaults delete io.github.g761007.trident-ios ForceBackend
```

When ios-deploy is forced, Wi-Fi devices stay in the list but can't be installed on (ios-deploy is USB only).

## Installs at the same time

The default is 3. `1` installs one device after the other. `ios-deploy` and Wi-Fi devices always install one at a time.

```bash
defaults write io.github.g761007.trident-ios MaxConcurrentInstalls 2
```

Go back to the default:

```bash
defaults delete io.github.g761007.trident-ios MaxConcurrentInstalls
```
