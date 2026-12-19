#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

#include <shellapi.h>

#include "resource.h"

// Wave: bandeja do Windows. Fechar a janela no X esconde o app em vez de
// encerrar, para os avisos continuarem chegando; o ícone ao lado do relógio
// abre de novo ou sai de vez. Abrir o Wave outra vez (atalho) só mostra a
// janela que já existe (ver main.cpp).
namespace {
constexpr UINT kMensagemDaBandeja = WM_APP + 1;
constexpr UINT kAbrir = 1;
constexpr UINT kSair = 2;
const UINT kMostrar = ::RegisterWindowMessage(L"WaveMostrarJanela");
const UINT kBarraRecriada = ::RegisterWindowMessage(L"TaskbarCreated");
bool icone_posto = false;

bool EmPortugues() {
  return PRIMARYLANGID(::GetUserDefaultUILanguage()) == LANG_PORTUGUESE;
}

void PoeIcone(HWND hwnd) {
  NOTIFYICONDATA dados = {};
  dados.cbSize = sizeof(dados);
  dados.hWnd = hwnd;
  dados.uID = 1;
  dados.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  dados.uCallbackMessage = kMensagemDaBandeja;
  dados.hIcon = ::LoadIcon(::GetModuleHandle(nullptr),
                           MAKEINTRESOURCE(IDI_APP_ICON));
  wcscpy_s(dados.szTip, L"Wave");
  icone_posto = ::Shell_NotifyIcon(NIM_ADD, &dados) != FALSE;
}

void TiraIcone(HWND hwnd) {
  if (!icone_posto) return;
  NOTIFYICONDATA dados = {};
  dados.cbSize = sizeof(dados);
  dados.hWnd = hwnd;
  dados.uID = 1;
  ::Shell_NotifyIcon(NIM_DELETE, &dados);
  icone_posto = false;
}

void Mostra(HWND hwnd) {
  ::ShowWindow(hwnd, ::IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
  ::SetForegroundWindow(hwnd);
}

void Menu(HWND hwnd) {
  HMENU menu = ::CreatePopupMenu();
  const bool pt = EmPortugues();
  ::AppendMenu(menu, MF_STRING, kAbrir, pt ? L"Abrir o Wave" : L"Open Wave");
  ::AppendMenu(menu, MF_STRING, kSair, pt ? L"Sair" : L"Quit");
  POINT ponto;
  ::GetCursorPos(&ponto);
  ::SetForegroundWindow(hwnd);
  const UINT escolha = ::TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON, ponto.x, ponto.y,
      0, hwnd, nullptr);
  ::DestroyMenu(menu);
  if (escolha == kAbrir) Mostra(hwnd);
  if (escolha == kSair) {
    TiraIcone(hwnd);
    ::DestroyWindow(hwnd);
  }
}
}  // namespace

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
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  PoeIcone(GetHandle());  // Wave: bandeja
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
  // Wave: bandeja (antes do Flutter, para o X não encerrar o app)
  if (message == kMostrar) {
    Mostra(hwnd);
    return 0;
  }
  if (message == kBarraRecriada) {
    icone_posto = false;
    PoeIcone(hwnd);
  }
  switch (message) {
    case WM_CLOSE:
      if (!icone_posto) PoeIcone(hwnd);
      if (icone_posto) {
        ::ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;  // sem bandeja, fecha como sempre
    case kMensagemDaBandeja:
      if (LOWORD(lparam) == WM_LBUTTONUP ||
          LOWORD(lparam) == WM_LBUTTONDBLCLK) {
        Mostra(hwnd);
      } else if (LOWORD(lparam) == WM_RBUTTONUP ||
                 LOWORD(lparam) == WM_CONTEXTMENU) {
        Menu(hwnd);
      }
      return 0;
    case WM_ENDSESSION:  // Windows desligando ou instalador pedindo para sair
      if (wparam) {
        TiraIcone(hwnd);
        ::DestroyWindow(hwnd);
        return 0;
      }
      break;
    case WM_DESTROY:
      TiraIcone(hwnd);
      break;
  }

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
