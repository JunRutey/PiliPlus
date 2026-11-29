# Windows 系统媒体控制（SMTC）落地记录

Windows 上接入系统媒体控制（SMTC）的调研与受阻原因，供后续恢复时参考。

## 现状

- Linux：通过 `audio_service_mpris` 接入 MPRIS（上游 #3355）
- macOS：`audio_service` 自带支持
- Windows：**缺失**。`main.dart` 的 Windows 分支不调用 `setupServiceLocator()`，
  `audio_service` 从未启动，键盘上的播放/暂停/上一首/下一首对 B 站视频无效，
  也没有任务栏上的媒体浮层。

上游把 SMTC 标记为 not_planned（#1415）、duplicate（#2559），
但那是在 Linux MPRIS 落地之前；现在属于平台间的功能对齐缺口。

## 候选方案

| 方案 | 版本 | 能力 | 需要 | 结论 |
|---|---|---|---|---|
| `audio_service_win` | 0.1.0 | 元数据、时间轴、播放状态、播放/暂停/上下首、媒体键 | C++/WinRT | **受阻**，见下 |
| `smtc_windows` | 1.1.0 | 同上 + shuffle/repeat | Rust 工具链 | 未尝试；封面只支持 URI，seek 流未暴露 |
| `flutter_media_session` | 3.3.0 | 跨平台 | — | 不是 audio_service 的 platform implementation，是平行 API |
| `windows_taskbar` | 1.1.2 | 只有任务栏（进度、覆盖图标、缩略图工具栏） | — | **不含 SMTC**，可另作他用 |
| win32 手搓 COM | 6.4.0 | 理论全能力 | — | win32 没有 `ISystemMediaTransportControls` 绑定，需自写 vtable |
| `media_kit` | 1.1.11 | — | — | 仓库内无任何 SMTC/MPRIS 集成 |

## 受阻原因

`audio_service_win` 是 `audio_service_platform_interface` 的 Windows 实现
（`flutter: implements:`），形态上与 `audio_service_mpris` 一致，
现有 `VideoPlayerServiceHandler` 已实现 play/pause/skipToNext/
skipToPrevious/seek，接上即可，无需改动播放器逻辑。

它用 C++/WinRT 实现，只需链接 `windowsapp.lib`，不需要 Rust 或 NuGet。
但编译需要 Windows SDK 里的 `platform.winmd`（C++/WinRT 专属元数据），
而 **GitHub Actions 的 windows-latest runner 不提供该文件**。

诊断步骤（在 `.github/workflows/win_x64.yml` 的 "Inspect Windows SDK layout"）实测：

```
WindowsSdkDir = （空）
C:\Program Files (x86)\Windows Kits\10\ 下有 bin / Catalogs / Include /
  Lib / References / UnionMetadata 等目录
整个 Kits 树递归搜索 platform.winmd —— 无结果
头文件存在：Include\10.0.26100.0\cppwinrt\winrt\windows.foundation.h
```

已尝试并排除：

- `/AI`、`/FU`、`/reference`、`LIBPATH` 四种指定方式都试过
- 递归搜索多个候选位置（`WindowsSdkDir` 环境变量、SDK 根目录、
  `CMAKE_WINDOWS_SDK_PATH` 的父目录）
- 补 `cppwinrt` 头文件的 include 路径

缺的是元数据文件本身，不是搜索路径的问题。`platform.winmd` 属可选 SDK 组件。

## 后续方向

1. **在 CI 里补装提供 `platform.winmd` 的 SDK 组件**——最直接。
   需要确认 GitHub runner 镜像能否通过 `choco` 或 VS 安装器补上。
2. **换用不依赖 C++/WinRT 元数据的实现**——
   `smtc_windows` 走 Rust，但同样需要 WinRT 元数据，未必可行。
   更稳的方向是用 COM 接口直接调 `ISystemMediaTransportControls`，
   走 `ISystemMediaTransportControlsInterop::GetForWindow`，
   不依赖 winmd（但要在 C++ 侧手写 COM 绑定）。
3. **在应用内自绘媒体控制浮层**——不依赖系统集成，收益有限。

## 已保留在历史里的改动

回退前的 C++/WinRT 构建配置（`/ZW`、`_HAS_EXCEPTIONS` 覆盖、
winmd 引用路径查找）保留在 commit `472af1c98`、`c9e45ed3b`、`606210966`。
若 CI 环境具备条件，可直接 cherry-pick 这三个 commit 恢复。

## 教训

引入依赖额外 SDK 组件的第三方插件前，**先验证构建可行性再合入**。
本次先合入插件再逐轮修构建配置，耗了四轮 CI（约一小时）才定位到
「runner 根本不提供 `platform.winmd`」这个根因。

下次应该先在 CI 里加一个诊断步骤，确认所需 SDK 组件存在，
再决定是否引入。
