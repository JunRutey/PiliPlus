#include "flutter_window.h"

#include <dwmapi.h>
#include <windows.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  method_channel_ = std::make_unique<
      flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "com.example.piliplus/window", &flutter::StandardMethodCodec::GetInstance());
  method_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        this->HandleMethodCall(call, std::move(result));
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // flutter_controller_->engine()->SetNextFrameCallback([&]() {
  //   this->Show();
  // });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  method_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (method_call.method_name() == "setDarkTitleBar") {
    const auto* arguments = method_call.arguments();
    if (arguments == nullptr || !std::holds_alternative<bool>(*arguments)) {
      result->Error("invalid_arguments", "expected a boolean argument");
      return;
    }
    ApplyDarkTitleBar(std::get<bool>(*arguments));
    result->Success();
    return;
  }
  if (method_call.method_name() == "setAutoStart") {
    const auto* arguments = method_call.arguments();
    if (arguments == nullptr || !std::holds_alternative<bool>(*arguments)) {
      result->Error("invalid_arguments", "expected a boolean argument");
      return;
    }
    SetAutoStart(std::get<bool>(*arguments));
    result->Success();
    return;
  }
  if (method_call.method_name() == "isAutoStartEnabled") {
    result->Success(flutter::EncodableValue(IsAutoStartEnabled()));
    return;
  }
  result->NotImplemented();
}

void FlutterWindow::ApplyDarkTitleBar(bool dark) {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  // 属性号 20 对应 DWMWA_USE_IMMERSIVE_DARK_MODE。
  // 19 是 Windows 10 1809-1909 的旧值，此处不需要兼容：
  // 那几个版本不满足项目 manifest 声明的最低系统要求。
  constexpr DWORD kDwmwaUseImmersiveDarkMode = 20;
  BOOL enable_dark_mode = dark ? TRUE : FALSE;
  // 老 SDK 上该属性会返回 E_INVALIDARG，这不是致命错误，忽略即可。
  DwmSetWindowAttribute(hwnd, kDwmwaUseImmersiveDarkMode,
                        &enable_dark_mode, sizeof(enable_dark_mode));
}

void FlutterWindow::SetAutoStart(bool enabled) {
  // HKCU 不需要管理员权限；写成 HKCU 的项也会出现在任务管理器的
  // 「启动应用」列表里，用户可以自行禁用。
  static const wchar_t kRunKey[] =
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
  static const wchar_t kValueName[] = L"PiliPlus";

  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, kRunKey, 0, nullptr,
                        REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, nullptr, &key,
                        nullptr) != ERROR_SUCCESS) {
    return;
  }

  if (enabled) {
    // 启动时静默进入托盘，不弹主窗口。
    wchar_t exe_path[MAX_PATH] = {0};
    const DWORD length = ::GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
    if (length > 0 && length < MAX_PATH) {
      const std::wstring command =
          L"\"" + std::wstring(exe_path) + L"\" --startup";
      ::RegSetValueExW(key, kValueName, 0, REG_SZ,
                       reinterpret_cast<const BYTE*>(command.c_str()),
                       static_cast<DWORD>(
                           (command.size() + 1) * sizeof(wchar_t)));
    }
  } else {
    ::RegDeleteValueW(key, kValueName);
  }
  ::RegCloseKey(key);
}

bool FlutterWindow::IsAutoStartEnabled() {
  static const wchar_t kRunKey[] =
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
  static const wchar_t kValueName[] = L"PiliPlus";

  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kRunKey, 0, KEY_QUERY_VALUE, &key) !=
      ERROR_SUCCESS) {
    return false;
  }
  wchar_t buffer[512] = {0};
  DWORD size = sizeof(buffer);
  DWORD type = 0;
  const LSTATUS status =
      ::RegQueryValueExW(key, kValueName, nullptr, &type,
                        reinterpret_cast<LPBYTE>(buffer), &size);
  ::RegCloseKey(key);
  return status == ERROR_SUCCESS && type == REG_SZ && buffer[0] != L'\0';
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
