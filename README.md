# 雪夜贝壳 · SnowNight

雪夜小手机的 iOS 壳（WKWebView），打开 https://xinchao-vps.tail613195.ts.net:8443/ 。

- GitHub Actions（macos-14）用 XcodeGen 生成工程，编出未签名的 IPA
- 下载 IPA 后在 Windows 上用 Sideloadly + Apple ID 签名安装（7 天重签一次）

## 改网址

`SnowNight/WebView.swift` 里的 `home`。

## 触发构建

Actions → build → Run workflow。构建完在 Artifacts 里下载 SnowNight-ipa。
