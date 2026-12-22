#include "flutter_window.h"

#include <optional>
#include <string>

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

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

  icon_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "om_khatabook/app_icon",
          &flutter::StandardMethodCodec::GetInstance());
  icon_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != "setAppIcon") {
          result->NotImplemented();
          return;
        }
        std::string preset = "assets/logo/app_logo.png";
        bool should_restart = false;
        if (const auto* args =
                std::get_if<flutter::EncodableMap>(call.arguments())) {
          auto p_it = args->find(flutter::EncodableValue("preset"));
          if (p_it != args->end()) {
            if (const auto* s = std::get_if<std::string>(&p_it->second)) {
              preset = *s;
            }
          }
          auto r_it = args->find(flutter::EncodableValue("restart"));
          if (r_it != args->end()) {
            if (const auto* b = std::get_if<bool>(&r_it->second)) {
              should_restart = *b;
            }
          }
        }

        const int icon_id =
            (preset.find("classic") != std::string::npos)
                ? IDI_APP_ICON_CLASSIC
                : IDI_APP_ICON;
        HINSTANCE h_inst = GetModuleHandle(nullptr);
        HWND hwnd = GetHandle();
        bool ok = false;
        if (hwnd != nullptr && h_inst != nullptr) {
          HICON big_icon = static_cast<HICON>(
              LoadImageW(h_inst, MAKEINTRESOURCEW(icon_id), IMAGE_ICON, 256,
                         256, LR_SHARED));
          HICON small_icon = static_cast<HICON>(
              LoadImageW(h_inst, MAKEINTRESOURCEW(icon_id), IMAGE_ICON, 32, 32,
                         LR_SHARED));
          if (big_icon != nullptr) {
            SendMessageW(hwnd, WM_SETICON, ICON_BIG,
                         reinterpret_cast<LPARAM>(big_icon));
            SetClassLongPtrW(hwnd, GCLP_HICON,
                             reinterpret_cast<LONG_PTR>(big_icon));
          }
          if (small_icon != nullptr) {
            SendMessageW(hwnd, WM_SETICON, ICON_SMALL,
                         reinterpret_cast<LPARAM>(small_icon));
            SetClassLongPtrW(hwnd, GCLP_HICONSM,
                             reinterpret_cast<LONG_PTR>(small_icon));
          }
          RedrawWindow(hwnd, nullptr, nullptr,
                       RDW_FRAME | RDW_INVALIDATE | RDW_UPDATENOW);
          ok = (big_icon != nullptr || small_icon != nullptr);
        }
        result->Success(flutter::EncodableValue(ok));

        if (should_restart) {
          wchar_t exe_path[MAX_PATH] = {0};
          if (GetModuleFileNameW(nullptr, exe_path, MAX_PATH) > 0) {
            STARTUPINFOW si = {};
            si.cb = sizeof(si);
            PROCESS_INFORMATION pi = {};
            if (CreateProcessW(exe_path, nullptr, nullptr, nullptr, FALSE, 0,
                               nullptr, nullptr, &si, &pi)) {
              CloseHandle(pi.hProcess);
              CloseHandle(pi.hThread);
            }
          }
          PostQuitMessage(0);
        }
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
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
