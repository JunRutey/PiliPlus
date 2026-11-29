#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // 处理来自 Dart 侧的窗口外观请求（标题栏明暗等）。
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // 依据 |dark| 设置原生标题栏的明暗。
  //
  // 原生标题栏只跟随系统主题，应用内切换主题时不会跟着变，
  // 于是暗色应用配浅色标题栏（或反过来），观感割裂。
  void ApplyDarkTitleBar(bool dark);

  // 设置开机自启。
  //
  // 写入 HKCU\Software\Microsoft\Windows\CurrentVersion\Run，
  // 不需要管理员权限，且会出现在任务管理器的「启动应用」列表里。
  void SetAutoStart(bool enabled);

  // 查询开机自启是否已开启。
  bool IsAutoStartEnabled();

  // 与 Dart 侧通信的通道。
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      method_channel_;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
