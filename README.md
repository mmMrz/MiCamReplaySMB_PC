# MiCamReplaySMB_PC

基于 Flutter 的 Windows 桌面工具，通过 SMB 直接浏览 NAS 上的小米摄像头录像，并按摄像头、日期和小时定位播放。

> **项目状态：早期开发预览。** 真实 NAS 环境下的长时间播放、HEVC 解码和 Release 安装包仍需验收。当前仓库不包含自动化测试目录。

## 功能

- 直接连接 SMB 共享，不映射网络盘符。
- 浏览录像根目录下的摄像头、日期和小时。
- 播放一分钟录像片段，支持暂停、跳转和时间轴定位。
- 使用本地缓存减少重复下载；不上传录像内容。

## 技术栈

- 框架：Flutter **3.50.1**
- 语言：Dart **3.14.0**（SDK 约束 `^3.14.0`）
- Windows 桌面端：Windows 10/11 x64；Windows runner 使用 Flutter 生成的 C++ 桌面嵌入层
- SMB：`dart_smb2 0.5.0`
- 视频：`media_kit` / libmpv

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

也可以双击 `一键测试.bat` 启动 Debug 版。运行输出会同时显示并写入 `build/flutter-run.log`。Release 构建命令：

```powershell
flutter build windows --release
```

## 连接与配置

1. 在登录页填写 NAS 服务器地址、共享名，以及可选的 SMB 用户名和密码。
2. 连接后选择录像根目录，再选择摄像头、日期和小时。
3. 勾选“记住连接”后，连接信息会保存在本机；密码经过混淆保存，**不属于强加密**。

配置文件位于 `%APPDATA%\MiCamReplayPC\config.json`；视频缓存位于 `%LOCALAPPDATA%\MiCamReplayPC\cache`。设置页可查看或清除缓存。请勿将包含个人连接信息的本机配置文件提交到仓库。

## 录像目录格式

```text
<共享>/<录像根目录>/<设备MAC>/<YYYYMMDDHH>/<MM>M<SS>S_<EPOCH>.mp4
```

程序以文件名中的 Unix 时间戳定位录像片段；不同设备目录名和文件名属于用户数据，不应提交到代码或示例中。

## 隐私与安全

- NAS 录像按只读方式访问，不上传录像内容、文件名或索引。
- 连接信息和缓存保存在本机；不要提交个人 IP、共享名、账号、密码或设备 MAC。
- 当前不提供正式版安装包，发布前需完成真实设备验收并确定开源许可证。
