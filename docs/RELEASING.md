# 发布 ReTime

`pack/Info.plist` 是版本号和构建号的来源。ReTime 1.2.3 对应构建号 6、标签 `v1.2.3` 和应用包 `ReTime.app`。为让旧版就地升级，应用继续使用 `com.qishi.desktopreminders` 以及原来的本地数据目录。

## 生成并验证预览包

在 macOS 上，从已安装 Apple 命令行开发工具的干净仓库副本运行。发布脚本构建同时支持 Apple 芯片和 Intel 的应用，检查签名、资源和最低系统版本，运行项目测试，然后生成 DMG 和 ZIP。DMG 中包含 `ReTime.app` 和指向 `/Applications` 的快捷方式，用户可以直接拖放安装。

```sh
./scripts/release.sh
(cd dist && shasum -a 256 -c ReTime-1.2.3-macOS-universal.dmg.sha256)
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

1.2.3 对应以下四个附件，校验文件与它所校验的安装包应成对发布。发布其他版本时，将文件名中的版本号改为对应版本。

| 用途 | 安装包 | SHA-256 校验文件 |
| --- | --- | --- |
| 默认下载，拖放安装 | `ReTime-1.2.3-macOS-universal.dmg` | `ReTime-1.2.3-macOS-universal.dmg.sha256` |
| 备用下载，解压安装 | `ReTime-1.2.3-macOS-universal.zip` | `SHA256SUMS.txt` |

若要为同一个版本另制公证包，请使用新的输出目录，例如 `./scripts/release.sh dist/1.2.3-notarized`。默认发行包采用 ad hoc 临时签名，发布说明须写明实际签名与公证状态。

**给已发布的 ZIP 补充 DMG**。先下载该版本公开的 ZIP 和 `SHA256SUMS.txt`，校验成功后用 `ditto -x -k` 解压。使用当前仓库的 `./scripts/make-dmg.sh <ReTime.app 路径> <输出.dmg 路径>` 将这份应用封装为镜像。进入镜像所在目录，运行 `shasum -a 256 ReTime-1.2.3-macOS-universal.dmg > ReTime-1.2.3-macOS-universal.dmg.sha256`。将 DMG 和这份校验文件追加到原发布页，这样已有 ZIP 下载和校验链接会继续可用。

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

3. **核对草稿。** 推送新标签会触发发布工作流。打开仓库的 **Releases**，核对预发布草稿中的标签、四个附件和签名状态。通过网页手工发布时，选择对应标签，上传上表的两个安装包和各自的校验文件，并勾选 **Pre-release**。
4. **发布并实测下载。** 填写版本说明、最低 macOS 版本和拖放安装步骤，点击 **Publish release**。以未登录用户的身份下载公开附件，分别运行上面的两条校验命令。挂载 DMG，确认其中的应用可复制到「应用程序」，推出磁盘后再打开已复制的应用。最后核对 README 中的 DMG 和 ZIP 下载入口。[ReTime 版本页](https://github.com/fantasea111/ReTime/releases)
5. **收回临时权限。** 若仅为本次推送生成了部署密钥，推送完成后即可在仓库 **Settings → Deploy keys** 中撤销对应公钥，并删除本机这一对临时密钥。已上传的提交、标签和下载附件会保留。下次上传使用当时获准的 Git 凭据。
