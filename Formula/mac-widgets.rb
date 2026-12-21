class MacWidgets < Formula
  desc "Goals, habits and deadlines on your desktop"
  homepage "https://github.com/prem-raichura/Mac-Widgets"
  url "https://github.com/prem-raichura/Mac-Widgets.git",
      tag:      "v2.16.0",
      revision: "23d61d39617572f586379087900d5bc5791f58a0"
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
