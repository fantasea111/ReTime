# 发布时溯

`pack/Info.plist` 定义应用显示名、版本和内部构建号。1.2.2 的构建号为 5。保留 `com.qishi.desktopreminders` 和历史数据目录，已有用户的提醒、草稿和偏好才会延续。

## 本地验证

在干净的仓库副本中执行以下命令。

```sh
./scripts/test.sh
./scripts/release.sh
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

`dist/` 包含可交给用户的应用 ZIP 和校验文件。重新制作 ZIP 或从预览版改为公证版时，可为同一版本传入新的输出目录，例如 `./scripts/release.sh dist/1.2.2-notarized`。默认构建使用 ad hoc 本机签名，适合开发预览。发布说明应标明实际签名与公证状态。

如果需要在已登录图形桌面的 Mac 上复验小窗，可运行仓库中的 `tests/BoardSmoke.swift`。测试会短暂显示自己的窗口，使用测试清单采集截图。

```sh
mkdir -p build/ui-check
xcrun swiftc -swift-version 5 -D DESKTOP_CHECKS src/*.swift tests/BoardSmoke.swift -o build/ui-check/board
build/ui-check/board build/ui-check/screenshots
```

## 用 Developer ID 发布给其他 Mac

在钥匙串中准备有效的 **Developer ID Application** 签名身份；使用 Apple 的 `notarytool store-credentials` 交互式保存公证凭据。下面的两个环境变量分别填签名身份名称和已经保存的配置名称。私钥及公证凭据留在钥匙串中。

```sh
SHISU_SIGN_IDENTITY='Developer ID Application: 你的签名身份 (TEAMID)' \
SHISU_NOTARY_PROFILE='你的钥匙串配置名称' \
./scripts/release.sh
```

签名构建使用 Hardened Runtime。启用公证时，脚本等待 Apple 返回结果，将公证票据装订到应用并重新打包。若只配置签名身份，发布说明应标为有 Developer ID 签名、尚未公证。可在另一台 Mac 上测试从网络下载、解压、首次打开及创建定时事项的完整流程。[Apple 的签名与公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## GitHub Release

常规 CI 检查源码和应用包。版本标签须和 `CFBundleShortVersionString` 对应，例如 `v1.2.2`。向 GitHub 推送对应标签后，发布工作流创建草稿并附上 ZIP 和 SHA-256 文件。维护者核对版本、附件及签名状态，再决定何时发布。若使用本机已公证的产物，ZIP 与校验文件应成对更新。[GitHub Releases 文档](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
