# Template for Casks/trident-ios.rb in the g761007/homebrew-tap repository.
# scripts/prepare-update.sh rewrites `version` and `sha256` for each release.
# `version` and `sha256` below are placeholders until the first Trident release (1.3.0) is
# published: `brew style` passes, `brew audit --online` only after the release asset exists.
cask "trident-ios" do
  version "1.3.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/g761007/trident-ios/releases/download/v#{version}/Trident-#{version}.zip"
  name "Trident"
  desc "Install iOS app builds onto several devices at once"
  homepage "https://github.com/g761007/trident-ios"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :tahoe

  app "Trident.app"

  # Trident 1.3 was called AppDeployX before (bundle id com.tw.AppDeployX): remove both.
  zap trash: [
    "~/Library/Caches/com.tw.AppDeployX",
    "~/Library/Caches/io.github.g761007.trident-ios",
    "~/Library/HTTPStorages/com.tw.AppDeployX",
    "~/Library/HTTPStorages/io.github.g761007.trident-ios",
    "~/Library/Preferences/com.tw.AppDeployX.plist",
    "~/Library/Preferences/io.github.g761007.trident-ios.plist",
    "~/Library/Saved Application State/com.tw.AppDeployX.savedState",
    "~/Library/Saved Application State/io.github.g761007.trident-ios.savedState",
  ]
end
