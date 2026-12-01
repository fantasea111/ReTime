# 发布 ReTime

`pack/Info.plist` 是版本号和构建号的来源。ReTime 1.2.3 对应构建号 6、标签 `v1.2.3` 和应用包 `ReTime.app`。为让旧版就地升级，应用继续使用 `com.qishi.desktopreminders` 以及原来的本地数据目录。

## 生成并验证预览包

在 macOS 上，从已安装 Apple 命令行开发工具的干净仓库副本运行。发布脚本会构建 Apple 芯片和 Intel 两种架构，校验应用签名、资源及最低系统版本，运行项目测试，再解压生成的 ZIP 复验。

```sh
./scripts/release.sh
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

1.2.3 的下载文件是 `dist/ReTime-1.2.3-macOS-universal.zip` 和 `dist/SHA256SUMS.txt`。两者来自同一次构建，需一起发布。若要为同一个版本另制公证包，请使用新的输出目录，例如 `./scripts/release.sh dist/1.2.3-notarized`。默认发行包采用 ad hoc 临时签名，发布说明须写明实际的签名和公证状态。

单独运行测试可用 `./scripts/test.sh`。如需在已登录图形桌面的 Mac 上复验悬浮窗，可使用独立示例清单运行窗口测试并生成截图。

```sh
mkdir -p build/ui-check
xcrun swiftc -swift-version 5 -D DESKTOP_CHECKS src/*.swift tests/BoardSmoke.swift -o build/ui-check/board
build/ui-check/board build/ui-check/screenshots
```

## 用 Developer ID 签名和公证

在钥匙串中准备有效的 **Developer ID Application** 签名身份，再用 Apple 的 `notarytool store-credentials` 交互式保存公证凭据。使用以下两个变量指定签名身份和已保存的钥匙串配置。

```sh
RETIME_SIGN_IDENTITY='Developer ID Application: 你的签名身份 (TEAMID)' \
RETIME_NOTARY_PROFILE='你的钥匙串配置名称' \
./scripts/release.sh dist/1.2.3-notarized
```

签名构建使用 Hardened Runtime。启用公证时，脚本等待 Apple 返回结果，将公证票据装订到应用，再打包校验。仅配置签名身份时，应在说明中注明「已使用 Developer ID 签名，尚未公证」。开发者证书及其私钥保存在钥匙串中。脚本也兼容 1.2.2 的 `SHISU_*` 环境变量，新配置可使用相应的 `RETIME_*` 名称。[Apple 签名与公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 上传到 GitHub

1. **确认远端。** 在本地运行 `git remote -v`，目标应为 `fantasea111/ReTime`。使用对仓库有写入权限的 Git 登录。若选用临时 SSH 部署密钥，仅将公钥登记到这个仓库并允许写入；私钥留在本机，用于向 GitHub 证明持有该密钥。[GitHub 部署密钥文档](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/managing-deploy-keys)
2. **固定源码版本。** 把测试通过的代码提交到 `main`。发布新版本前，在对应提交上创建和版本号一致的标签。下例假定当前提交就是要发布的 1.2.3，而且该标签尚未建立。

   ```sh
   git tag v1.2.3
   ./scripts/check-release-tag.sh v1.2.3
   git push --atomic origin main refs/tags/v1.2.3
   ```

3. **核对草稿。** 推送标签会触发发布工作流。它构建并校验 ZIP，再把 ZIP 和校验文件附到预发布草稿。打开仓库的 **Releases**，核对标签、文件名和签名状态。通过网页手工发布时，选择同一个现有标签，上传本地已校验的 ZIP 和同一次构建的校验文件，并勾选 **Pre-release**。已制作公证包时，应一次替换这两个附件。
4. **发布并实测下载。** 填写面向用户的版本说明、最低 macOS 版本和安装方法，点击 **Publish release**。用未登录窗口从公开发布页下载附件，运行 `shasum -a 256 -c SHA256SUMS.txt`，查看是否返回 `OK`。核对 README 的下载入口指向这次实际发布的 ZIP。[ReTime 版本页](https://github.com/fantasea111/ReTime/releases)
5. **收回临时权限。** 若仅为本次推送生成了部署密钥，推送完成后即可在仓库 **Settings → Deploy keys** 中撤销对应公钥，并删除本机这一对临时密钥。已上传的提交、标签和下载附件会保留。下次上传使用当时获准的 Git 凭据。
