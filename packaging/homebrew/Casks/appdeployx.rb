# Template for Casks/appdeployx.rb in the g761007/homebrew-tap repository.
# scripts/prepare-update.sh rewrites `version` and `sha256` for each release.
# The values below are the 1.2.0 release, used only so `brew audit` can check the template;
# the tap goes live with the first release that contains Sparkle (`auto_updates true`).
cask "appdeployx" do
  version "1.2.0"
  sha256 "72b997f8e4ba69a66edb18dd2a9ad0c56592f9e94b31cbcc0f1a160ce9909e1e"

  url "https://github.com/g761007/AppDeployX/releases/download/v#{version}/AppDeployX-#{version}.zip"
  name "AppDeployX"
  desc "Install iOS app builds onto several devices at once"
  homepage "https://github.com/g761007/AppDeployX"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :tahoe

  app "AppDeployX.app"

  zap trash: [
    "~/Library/Caches/com.tw.AppDeployX",
    "~/Library/HTTPStorages/com.tw.AppDeployX",
    "~/Library/Preferences/com.tw.AppDeployX.plist",
    "~/Library/Saved Application State/com.tw.AppDeployX.savedState",
  ]
end
