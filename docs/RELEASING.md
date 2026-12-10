# 发布 ReTime

Mac 和 Windows 共用版本号。打包前更新 `pack/Info.plist`、`windows/ReTime.csproj` 和 `windows/app.manifest`。用 `./scripts/check-release-tag.sh v<版本>` 核对两端的版本和构建号。下文文件名中的 `<版本>` 取本次构建的实际值。

## 发布附件

| 平台 | 安装包 | 对应的 SHA-256 校验文件 |
| --- | --- | --- |
| Windows 10 22H2 或 Windows 11，x64 | `ReTime-<版本>-Windows-x64-Setup.exe` | `ReTime-<版本>-Windows-x64-Setup.exe.sha256` |
| macOS 13 及以上，Apple 芯片及 Intel | `ReTime-<版本>-macOS-universal.dmg` | `ReTime-<版本>-macOS-universal.dmg.sha256` |
| macOS 备用 ZIP | `ReTime-<版本>-macOS-universal.zip` | `SHA256SUMS.txt` |

## 取得通过安装测试的 Windows EXE

1. 在 GitHub Actions 中打开对应源码的 **Windows installer** 运行记录。确认构建和窗口测试，以及安装、启动、升级、卸载测试均通过。如果发布提交只改了文档，可以用 `git diff <已测试提交> <发布提交> -- windows .github/workflows/windows.yml LICENSE` 核对两个提交的 Windows 输入是否一致。
2. 从该次运行的 **Artifacts** 下载 `ReTime-Windows-x64`。将归档的 SHA-256 与 GitHub 在该附件旁显示的摘要比对，然后解压，取出表中的 EXE 和同名校验文件。
3. 运行下列 PowerShell 命令核对 EXE，并将结果与运行摘要中的安装包哈希比对。上传到 Release 的就是这一份通过安装测试的 EXE。

```powershell
$version = ([xml](Get-Content -Raw windows/ReTime.csproj)).Project.PropertyGroup.Version
$exe = "windows/dist/ReTime-$version-Windows-x64-Setup.exe"
$expected = ((Get-Content -Raw "$exe.sha256").Trim() -split '\s+')[0]
$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $exe).Hash
if ($actual -ne $expected) { throw 'EXE 校验失败' }
$actual
```

在发布说明中附上本次 Windows 测试的运行链接和安装包校验值。安装包默认使用当前用户账户。

在 Windows 本机复验时，安装 .NET SDK、.NET Framework 4.8 参考程序集和 NSIS 3，运行 `./windows/build.ps1 -Test`。在干净的测试账户中，可继续运行 `windows/installer/test-install.ps1`，将安装程序和构建出的应用路径分别传给 `-Setup` 与 `-App`。

## 生成 macOS 安装包

在装有 Xcode 或命令行开发工具的 Mac 上运行以下命令。脚本构建 Apple 芯片和 Intel 双架构应用，运行测试，验证签名和图标，挂载 DMG 检查拖放安装入口，并生成备用 ZIP。

```sh
./scripts/release.sh
version="$(plutil -extract CFBundleShortVersionString raw pack/Info.plist)"
(cd dist && shasum -a 256 -c "ReTime-$version-macOS-universal.dmg.sha256")
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

如需单独验证应用，可运行 `./scripts/test.sh`。已登录图形桌面时，还可以编译窗口测试，在独立示例清单里复验模式切换、输入时间预览、置顶、置底和侧签操作。

```sh
mkdir -p build/ui-check
xcrun swiftc -swift-version 5 -D DESKTOP_CHECKS src/*.swift tests/BoardSmoke.swift -o build/ui-check/board
build/ui-check/board build/ui-check/screenshots
```

默认脚本生成 ad hoc 签名的 macOS 预览包。制作 Developer ID 公证包时，在钥匙串中准备 **Developer ID Application** 证书，并通过 `notarytool store-credentials` 保存公证凭据，再选择新的输出目录运行发布脚本。

```sh
RETIME_SIGN_IDENTITY='Developer ID Application: 你的签名身份 (TEAMID)' \
RETIME_NOTARY_PROFILE='你的钥匙串配置名称' \
./scripts/release.sh "dist/$version-notarized"
```

脚本会等待 Apple 返回公证结果，并验证装订后的应用与磁盘镜像。发布说明中的签名状态应对应实际上传的文件。[Apple 公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 发布到 GitHub

1. 将通过测试的源码和 README 下载入口合入 `main`，确认 `git remote -v` 指向 `fantasea111/ReTime`。对准备发布的提交核对版本并推送新标签。发布新的预览版时，从已核对的版本号生成标签。

   ```sh
   version="$(plutil -extract CFBundleShortVersionString raw pack/Info.plist)"
   ./scripts/check-release-tag.sh "v$version"
   git tag "v$version"
   git push --atomic origin main "refs/tags/v$version"
   ```

2. **Draft macOS release** 工作流会在标签触发后生成预发布草稿，附上 DMG、备用 ZIP 和两份校验文件。在同一草稿中添加已验证的 Windows EXE 和同名校验文件。核对表中的六个文件、预发布选项和标签。
3. 在仓库简介、README 和草稿说明的开头介绍本版亮点。用可以复现的输入或操作说明改进，再提供 Windows EXE 和 macOS DMG 的直接下载链接、安装方法与签名状态。保留草稿正文中的隐藏提交标记，点击 **Publish release**。
4. 在未登录的浏览器中打开 README，分别下载 EXE、DMG、备用 ZIP 和对应的校验文件。使用上面的命令核对下载内容。将 EXE 与 Windows 测试记录中的哈希比对，将 DMG 和 ZIP 与标签工作流生成的对应校验文件比对。Windows 应能从 EXE 启动安装向导，macOS 应能挂载 DMG、将 ReTime 拖入「应用程序」。[GitHub 发布页](https://github.com/fantasea111/ReTime/releases)
