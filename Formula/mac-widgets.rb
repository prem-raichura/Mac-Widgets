class MacWidgets < Formula
  desc "Goals, habits, music and weather on your desktop"
  homepage "https://github.com/prem-raichura/Mac-Widgets"
  url "https://github.com/prem-raichura/Mac-Widgets.git",
      tag:      "v3.0.2",
      revision: "a839f139dd4b47867f612a3db5c825e5ed955390"
  license "MIT"
  head "https://github.com/prem-raichura/Mac-Widgets.git", branch: "main"

  depends_on macos: :tahoe

  def install
    system "scripts/build.sh", "--package", buildpath/"package"
    prefix.install "package/MAC Widgets.app"
    libexec.install "scripts/install.sh"
    # Homebrew may not write to /Applications while it installs, so this command does it.
    (bin/"mac-widgets").write <<~SH
      #!/bin/bash
      exec "#{opt_libexec}/install.sh" "#{opt_prefix}/MAC Widgets.app"
    SH
  end

  def caveats
    <<~EOS
      To put the app in Applications and open it, run:
        mac-widgets
      Run it again after each upgrade.
    EOS
  end

  test do
    system "codesign", "--verify", "--deep", "--strict", prefix/"MAC Widgets.app"
  end
end
