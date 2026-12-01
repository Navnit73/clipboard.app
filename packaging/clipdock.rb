cask "clipdock" do
  version "0.1.0"
  sha256 "REPLACE_WITH_NOTARIZED_DMG_SHA256"

  url "https://clipdock.app/releases/ClipDock-#{version}.dmg"
  name "ClipDock"
  desc "Local-first, privacy-focused macOS clipboard manager"
  homepage "https://clipdock.app"

  depends_on macos: ">= :sonoma"

  app "ClipDock.app"

  zap trash: [
    "~/Library/Application Support/ClipDock",
    "~/Library/Preferences/com.clipdock.app.plist",
  ]
end
