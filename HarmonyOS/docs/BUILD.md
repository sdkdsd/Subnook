# 构建和复现

工程可以独立打开，不依赖 Android 源码、其他应用工程、开发者账户或签名文件。下列命令均以解压后的源码根目录为起点，该目录包含 `build-profile.json5` 和 `entry/`。命令行示例使用 Linux x86_64、Bash 和 UTF-8 文件系统。

## 已验证的工具链

| 用途 | 华为 Command Line Tools | SDK | Hvigor | 随附 Node |
| --- | --- | --- | --- | --- |
| 默认构建和页面预览 | 5.1.0.840 | 5.1.0.125，API 18 Release | 5.18.5 | 18.20.1 |
| 兼容性构建 | 26.0.1.290 | 26.0.1.120，API 26.0.1 Beta1 | 6.26.21 | 24.14.1 |

使用 OpenJDK 21 和 Python 3.12。两个构建都采用 Stage 模型、release、兼容 API 12。版本标识以实际编译出的 HAP 清单为准。关于新工具链可参阅华为的 [26.0.1 版本说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/overview-2601)。用于实机调试时仍需核对设备系统支持的 API。

## 1. 默认工程

将环境变量改成自己本机工具链的绝对路径。`HARMONY_TOOLS` 指向含有 `sdk`、`bin`、`tool/node` 和 `hvigor` 的目录。脚本使用工具链自带的 Node 和 Hvigor。命令不会启动安装、签名配置或发布。

```bash
export HARMONY_TOOLS=/opt/harmony/5.1.0.840/command-line-tools
export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
export PATH="$HARMONY_TOOLS/tool/node/bin:$JAVA_HOME/bin:$PATH"
bash scripts/build.sh
python3 scripts/verify_hap.py
bash scripts/test.sh
```

输出为 `entry/build/default/outputs/default/entry-default-unsigned.hap`。构建器可能会打印未启用混淆和没有签名配置两条警告。项目的 `signingConfigs` 为空，未配置签名身份。构建日志出现 Hvigor 内置任务名 SignHap 并不表示签名执行过。校验脚本会检查 ZIP 结构、清单、入口、权限、资源和字节码，并输出 SHA-256。相同源代码可重复构建，压缩时间等元数据可能导致不同机器的文件摘要有差异。

也可在已安装匹配 SDK 的 DevEco Studio 打开本目录，选择 default 产品和 entry 模块执行构建。仅查看源码、运行本地测试或生成未签名包不需要把签名信息写进工程。项目没有需要下载的第三方运行依赖，预设和图标已随源码提供。

## 2. API 26.0.1 Beta1 兼容性构建

使用不存在的新路径。复制脚本会排除构建缓存、本地属性和常见签名文件，仅在副本调整目标 SDK，保留最低 API。两套工具链的 Hvigor 缓存应分开。

```bash
dest="$(pwd)/../Subnook-build-26"
python3 scripts/api26.py "$dest"
HARMONY_TOOLS=/opt/harmony/26.0.1.290/command-line-tools \
HVIGOR_USER_HOME="$HOME/.hvigor-subnook-26" \
  bash "$dest/scripts/build.sh"
python3 scripts/verify_hap.py \
  entry/build/default/outputs/default/entry-default-unsigned.hap \
  "$dest/entry/build/default/outputs/default/entry-default-unsigned.hap"
```

两个产物使用同一个包名和版本，供不同 SDK 兼容性验证。请勿将它们当作两套要同时安装的程序。

## 3. 业务回归与原版 Kotlin 交叉校验

`bash scripts/test.sh` 从 `entry/src/main/ets/model` 复制同一份业务源码到 `.tests`，使用工具链的 TypeScript 编译器严格检查，并用 Node 内置测试器运行。固定合成样本位于 `tests/fixtures/`。系统服务测试直接转译实际服务文件，只替换系统套件接口，文件读写落到临时目录。没有华为工具链时，也可使用 Node 18.20+ 与全局 TypeScript 5.x 运行这部分测试，省略 `HARMONY_TOOLS` 即可。

选做的 Kotlin 对照需要独立的[原版源码快照](https://github.com/sdkdsd/Subnook/archive/4e2255b8ed3f6addf7450823c299f425395a6e03.zip)。把下列路径换成包含 `Subnook/app/src/main/java` 的快照根目录。首次运行 `--download` 只按 `tests/reference/maven.lock` 从 Maven Central 取指定版本及校验值的开发依赖。缓存齐全时省略此选项即可离线运行。

```bash
bash scripts/test.sh
python3 scripts/check_android.py /path/to/android-snapshot --download
```

该脚本在临时目录保留 Kotlin 序列化字段，移除仅供 Android Room 使用的注解和导入，抽取原 AppSettings、BackupFile、RateTable 等声明，连同原始 Billing.kt、Currencies.kt 在 JVM 上编译。Kotlin 读取由鸿蒙模型导出的 JSON，验证 PNG，再反向导出供鸿蒙模型检查，另生成 1,200 组账期、金额和汇率样本。脚本只读原版源码，不需要 Android SDK，也不构建 APK。

## 4. 原生页面预览

为便于没有目标手机时检查页面，脚本可以创建独立的内存测试副本。每个目标必须是新的工程外目录。空首页、省略演示数据的流程和卡片都可以单独复现。

```bash
python3 scripts/preview_copy.py ../preview-empty
python3 scripts/preview_copy.py ../preview-demo --demo
python3 scripts/preview_copy.py ../preview-import --fixture
python3 scripts/preview_copy.py ../preview-large --demo --card large
```

在匹配版本的 DevEco Studio 中对副本的 `entry/src/main/ets/pages/Index.ets` 使用页面预览。该模式替换文件、联网、系统通知和卡片管理等适配器。导入模式只返回内置合成文件。卡片模式把同一份 FormKit 页面绑定到本地测试数据。标有 `PREVIEW_ONLY` 的副本会被构建脚本拒绝，不能用作交付包。发布工程的首页不含演示账本。

### 选做的 Linux 自动点击复测

已随包提供页面用例、只读隔离启动脚本和 SDK Previewer 驱动。该组合依赖 API 18 SDK 的 Linux 预览接口。使用独立的测试环境，需有 Python 3.12、websockets 16、GCC、Xvfb、X11 的 xauth 与 xdpyinfo、mcookie、可创建用户命名空间的 bubblewrap、字体及 SDK 图形运行库。预览器监听本机端口 22983，编译时使用 9345，虚拟显示为 :77。同一时间只运行一组。

Linux 预览器需要 OpenHarmony 的 zlib 和 minizip 符号。将 `SUBNOOK_ZLIB_SOURCE` 设为[该开源依赖的固定快照](https://github.com/openharmony/third_party_zlib/tree/a530b5aaf9e5dda7d9b3d98cb21ea5ae277953ef)根目录的绝对路径。脚本只将所需动态库编译到测试输出目录。SDK 及该依赖不随工程分发。

```bash
export HARMONY_TOOLS=/opt/harmony/5.1.0.840/command-line-tools
export SUBNOOK_ZLIB_SOURCE=/path/to/third_party_zlib
for variant in empty demo import small large
do
  bash scripts/preview_linux.sh "../subnook-test-$variant" "$variant" || break
done
```

每组会在新目录的 `logs/` 下产生检查结果、页面快照和控件树。为匹配这一 Linux 预览器的加载路径，脚本只在测试副本提供 `entry/ets/pages/Index` 别名。交付 HAP 仍使用 `pages/Index`。不同 SDK 或机型的对话框可能改变坐标，自动化结果应结合画面检查。实际系统权限、文件选择器及桌面交互请按[设备验收单](DEVICE_TEST.md)复核。

## 5. 可选的资源再生成

交付源码已经包含全部离线资源。仅在希望核对生成过程时，于独立工程副本执行以下命令。第二项输入为 [@material-design-icons/svg 0.14.15 压缩档](https://registry.npmjs.org/@material-design-icons/svg/-/svg-0.14.15.tgz)，脚本会先校验固定的 SHA-512。

```bash
python3 scripts/import_catalog.py /path/to/android-snapshot
python3 scripts/import_design.py /path/to/svg-0.14.15.tgz
```

## 6. 重新打包源码

在未经修改的默认源码根目录运行 `python3 scripts/package_source.py ../Subnook-HarmonyOS-1.1.0-source.zip`。该脚本使用固定顺序、时间戳和文件范围，拒绝覆盖已经存在的 ZIP。默认不包含构建产物、工具链、Git 目录、临时预览和本机缓存。完整交付包可在解压后的顶层目录运行 `sha256sum -c SHA256SUMS`，核对源码、产物与证据。
