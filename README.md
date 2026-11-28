# MiCamReplaySMB_PC

基于 Flutter 的 Windows 桌面工具，通过 SMB 直接浏览 NAS 上的小米摄像头录像，并按摄像头、日期和小时定位播放。

> **项目状态：功能可用，待真机长时间验收。** `flutter analyze` / `flutter test` / `flutter build windows --debug` 均通过；真实 NAS 上的长时间连播、2K HEVC 解码与 Release 安装包仍需人工跑一遍。

## 功能

- 直接连接 SMB 共享，不映射网络盘符。
- 记住最近连接；上次存过录像根目录时，启动会自动重连并回到上次的摄像头（是否保存凭据由「记住连接」决定）。
- 浏览录像根目录下的摄像头、月历与 24 格小时条。切换日期是本地数据、瞬时完成；切摄像头/切小时要向 NAS 列一次目录（走 SMB，NAS 正常时几百毫秒，期间只有状态文字，不锁界面）。
- 整小时连续播放：播完自动接下一段，缺片跳过并提示"缺少约 N 秒录像"。
- 播放控制：播放/暂停、←/→ 相对跳 10 秒、Home 回本小时开头、音量、时间轴拖动定位（拖动中 250 ms 取一帧预览，松手才定位）；暂停中拖动不会自动恢复播放。
- 片段缓存：下载完成后原子落盘，顺序预取后段，命中不重复下载；设置页可设缓存上限、重新统计、清空缓存。
- 不上传录像内容，不写 NAS。

## 快捷键

| 键 | 作用 |
|---|---|
| `Space` | 播放 / 暂停（出错时变为重试） |
| `←` / `→`（或 `J` / `L`） | 后退 / 前进 10 秒 |
| `↑` / `↓` | 音量 +5 / -5 |
| `Home` | 回到本小时开头 |
| `F` / `Esc` | 进入 / 退出全屏（最大化） |

仅在主界面（月历/播放器）生效，设置页或弹窗打开时不抢键。

## 技术栈

- 框架：Flutter **3.50.1**
- 语言：Dart **3.14.0**（SDK 约束 `^3.14.0`）
- Windows 桌面端：Windows 10/11 x64；Windows runner 使用 Flutter 生成的 C++ 桌面嵌入层
- SMB：`dart_smb2 0.5.0`
- 视频：`media_kit` / libmpv，停在 `VideoEngine` 抽象后，UI 不直接依赖。**目前用默认参数**：精确 seek（`hr-seek`）与硬解顺序都没显式配置，属待办。

## 目录结构

```text
lib/domain/   纯函数：命名解析、时间轴、格式化
lib/data/     SMB、缓存、配置、连接记录、播放引擎实现
lib/app/      状态中心：会话、播放、模型、预取、下载回调
lib/ui/       页面与 widgets/ 下的可复用部件
lib/native/   dart:ffi 窗口控制（最大化/还原）
test/         单元与架构测试（含 arch/ 的分层与硬编码检查）
tool/         调试脚本（debug_run.ps1）
```

## 环境要求

- Flutter 3.50.1（包含 Dart 3.14.0）并将 Flutter `bin` 加入 `PATH`。
- Visual Studio 2022，安装“使用 C++ 的桌面开发”组件及 Windows SDK、CMake。
- 首次获取依赖需要联网。Windows Flutter 插件构建需要符号链接支持；如果 Flutter 提示 symlink support，请启用 Windows 开发者模式。

## 运行

在仓库根目录执行：

```powershell
flutter pub get
flutter run -d windows
```

也可以双击 `一键测试.bat` 启动 Debug 版（内部走 `tool/debug_run.ps1`）。运行输出会同时显示并写入 `build/flutter-run.log`。Release 构建与部署：

```powershell
flutter build windows --release
deploy_release.bat
```

`deploy_release.bat` 只是把 `build\windows\x64\runner\Release` 整个目录（含 `data\` 与 DLL）拷到部署位置并同步 `ico`，**不是安装包**。

## 测试与验证

```powershell
D:\dev_src\flutter\bin\dart.bat format lib test
D:\dev_src\flutter\bin\flutter.bat analyze
D:\dev_src\flutter\bin\flutter.bat test
D:\dev_src\flutter\bin\flutter.bat build windows --debug
```

`test/` 当前 **72 例**，覆盖命名/时间轴/格式化等纯函数的全部边界，缓存与配置的落盘/兜底/并发，连接记录的脱敏，以及播放状态机的装载、切段、空洞、重试、错误与缓存标记；`test/arch/structure_test.dart` 额外守住工程红线（`lib/` 内无 `print`、不硬编码真实 MAC/IP、分层依赖方向、domain 不依赖 Flutter 与本地时区 API）。

## 连接与配置

1. 在登录页填写 NAS 服务器地址、共享名，以及可选的 SMB 用户名和密码。
2. 连接后选择录像根目录，再选择摄像头、日期和小时。
3. 勾选“记住连接”后，连接信息会保存在本机；密码经过混淆保存，**不属于强加密**。

配置文件位于 `%APPDATA%\MiCamReplayPC\`（`config.json` 存每个连接的根目录/最后摄像头/缓存上限，`connections.json` 存最近 10 条连接，密码做 XOR+Base64 混淆）；视频缓存位于 `%LOCALAPPDATA%\MiCamReplayPC\cache`。设置页可查看或清除缓存。请勿将包含个人连接信息的本机配置文件提交到仓库。

## 录像目录格式

```text
<共享>/<录像根目录>/<设备MAC>/<YYYYMMDDHH>/<MM>M<SS>S_<EPOCH>.mp4
```

程序以文件名中的 Unix 时间戳定位录像片段；不同设备目录名和文件名属于用户数据，不应提交到代码或示例中。

## 隐私与安全

- NAS 录像按只读方式访问，不上传录像内容、文件名或索引。
- 连接信息和缓存保存在本机；不要提交个人 IP、共享名、账号、密码或设备 MAC。
- 当前没有安装包（NSIS/MSIX 都没做），发布只有 `deploy_release.bat` 拷贝出来的 Release 目录；正式对外前需完成真实设备验收并确定开源许可证。
