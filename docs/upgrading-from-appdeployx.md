# Upgrading from AppDeployX 1.2

Back to the [README](../README.md).

Trident 1.3 is the next version of AppDeployX, under a new name and a new bundle id (`io.github.g761007.trident-ios`). AppDeployX 1.2 cannot update itself, so install Trident once by hand or with Homebrew (see [Install & updates](../README.md#install--updates)). In-app updates start with Trident 1.3.

- On first launch Trident **copies** your AppDeployX settings: device groups, the devices each app was last installed to, build search folders, *Launch after install* and the concurrency setting. The apps you used recently become the sidebar's apps, numbered ⌘1, ⌘2… by most recent use. AppDeployX's own settings are only read, never changed: you can keep using 1.2 side by side. Only `brew uninstall --cask --zap trident-ios` also deletes AppDeployX 1.2's settings on this Mac.
- `ForceBackend` is not copied (set it again if you use it, see [Advanced settings](advanced-settings.md#force-one-install-tool)), and macOS asks again for permission to show notifications.
- Remove `AppDeployX.app` when you no longer need it; it is not removed for you.

What changed in 1.3: [release notes](release-notes/1.3.0.md).
