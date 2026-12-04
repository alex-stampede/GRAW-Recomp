#pragma once

#include <algorithm>
#include <array>
#include <atomic>
#include <filesystem>
#include <fstream>
#include <functional>
#include <string>
#include <utility>

#include <imgui.h>
#include <rex/cvar.h>
#include <rex/ui/imgui_dialog.h>
#include <toml++/toml.hpp>

namespace graw::ui {

extern std::atomic<bool> press_start_visible;

class PcOptions final : public rex::ui::ImGuiDialog {
 public:
  PcOptions(rex::ui::ImGuiDrawer* drawer, std::filesystem::path config_path,
            std::function<bool()> restart, bool show_button)
      : ImGuiDialog(drawer), config_path_(std::move(config_path)),
        restart_(std::move(restart)), show_button_(show_button) {}

  void Toggle() {
    if (open_) {
      open_ = false;
      return;
    }
    const auto width = rex::cvar::GetFlagByName("video_mode_width");
    for (int i = 0; i < int(kSizes.size()); ++i) {
      if (width == std::to_string(kSizes[i][0])) size_ = i;
    }
    const auto language = rex::cvar::GetFlagByName("user_language");
    for (int i = 0; i < int(kLanguageIds.size()); ++i) {
      if (language == std::to_string(kLanguageIds[i])) language_ = i;
    }
    if (saved_size_ >= 0) size_ = saved_size_;
    if (saved_language_ >= 0) language_ = saved_language_;
    fullscreen_ = rex::cvar::Query<bool>("fullscreen");
    mouse_ = rex::cvar::Query<bool>("mnk_mouse");
    for (size_t i = 0; i < kBindings.size(); ++i) {
      bindings_[i] = rex::cvar::GetFlagByName(kBindings[i].flag);
    }
    message_.clear();
    open_ = true;
  }

 protected:
  void OnDraw(ImGuiIO&) override {
    const bool draw_button = show_button_ && press_start_visible.load(std::memory_order_relaxed) &&
                             !open_ && !ImGui::IsPopupOpen(nullptr, ImGuiPopupFlags_AnyPopupId);
    if (!open_ && !draw_button) return;

    const auto* viewport = ImGui::GetMainViewport();
    constexpr ImVec4 ink(.014f, .041f, .049f, .98f);
    constexpr ImVec4 panel(.04f, .12f, .14f, 1.f);
    constexpr ImVec4 active(.10f, .35f, .38f, 1.f);
    constexpr ImVec4 teal(.26f, .65f, .67f, 1.f);
    constexpr ImVec4 text(.77f, .91f, .91f, 1.f);
    constexpr ImVec4 orange(1.f, .53f, .22f, 1.f);
    const std::pair<ImGuiCol, ImVec4> colors[] = {
        {ImGuiCol_WindowBg, ink}, {ImGuiCol_PopupBg, ink}, {ImGuiCol_Border, teal},
        {ImGuiCol_TitleBg, panel}, {ImGuiCol_TitleBgActive, panel},
        {ImGuiCol_Text, text}, {ImGuiCol_Button, panel}, {ImGuiCol_ButtonHovered, active},
        {ImGuiCol_ButtonActive, active}, {ImGuiCol_FrameBg, panel},
        {ImGuiCol_FrameBgHovered, active}, {ImGuiCol_FrameBgActive, active},
        {ImGuiCol_Header, panel}, {ImGuiCol_HeaderHovered, active}, {ImGuiCol_HeaderActive, active},
        {ImGuiCol_CheckMark, orange}, {ImGuiCol_Tab, panel}, {ImGuiCol_TabHovered, active},
        {ImGuiCol_TabSelected, active}, {ImGuiCol_TabSelectedOverline, teal},
        {ImGuiCol_Separator, active}, {ImGuiCol_ScrollbarGrab, active},
        {ImGuiCol_ScrollbarGrabHovered, teal}, {ImGuiCol_ScrollbarGrabActive, teal},
        {ImGuiCol_NavCursor, orange},
    };
    for (const auto& [slot, color] : colors) ImGui::PushStyleColor(slot, color);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowRounding, 5.f);
    ImGui::PushStyleVar(ImGuiStyleVar_FrameRounding, 3.f);
    ImGui::PushStyleVar(ImGuiStyleVar_FrameBorderSize, 1.f);

    if (draw_button) {
      const float title_width = std::min(viewport->Size.x, viewport->Size.y * 16.f / 9.f);
      const auto center = viewport->GetCenter();
      ImGui::SetNextWindowPos(ImVec2(center.x - title_width * .35f, center.y + title_width * .155f),
                              ImGuiCond_Always);
      ImGui::Begin("##graw-pc-options-button", nullptr,
                   ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_AlwaysAutoResize |
                   ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoFocusOnAppearing |
                   ImGuiWindowFlags_NoBackground | ImGuiWindowFlags_NoNav);
      ImGui::PushStyleColor(ImGuiCol_Text, orange);
      if (ImGui::Button("AJUSTES PC   [F10]")) Toggle();
      ImGui::PopStyleColor();
      ImGui::End();
    }
    if (open_) DrawSettings(*viewport);
    ImGui::PopStyleVar(3);
    ImGui::PopStyleColor(IM_ARRAYSIZE(colors));
  }

 private:
  struct Binding { const char* label; const char* flag; const char* grfs; };
  static constexpr std::array<std::array<int, 2>, 4> kSizes{{
      {1280, 720}, {1920, 1080}, {2560, 1440}, {3840, 2160}}};
  static constexpr const char* kSizeNames[] = {"720p", "1080p", "1440p", "2160p"};
  static constexpr const char* kLanguages[] = {"English", "Deutsch", "Français", "Español", "Italiano"};
  static constexpr std::array kLanguageIds{1, 3, 4, 5, 6};
  static constexpr std::array kBindings{
      Binding{"A / Confirmar", "keybind_a", "Semicolon,Space"},
      Binding{"B / Volver", "keybind_b", "Quote,Backspace"},
      Binding{"X", "keybind_x", "L"}, Binding{"Y", "keybind_y", "P"},
      Binding{"LT", "keybind_left_trigger", "Q,I"}, Binding{"RT", "keybind_right_trigger", "E,O"},
      Binding{"LB", "keybind_left_shoulder", "1"}, Binding{"RB", "keybind_right_shoulder", "3"},
      Binding{"Start", "keybind_start", "X,Return"}, Binding{"Back", "keybind_back", "Z,Tab"},
      Binding{"LS arriba", "keybind_lstick_up", "W"}, Binding{"LS abajo", "keybind_lstick_down", "S"},
      Binding{"LS izquierda", "keybind_lstick_left", "A"}, Binding{"LS derecha", "keybind_lstick_right", "D"},
      Binding{"Clic LS", "keybind_lstick_press", "F"},
      Binding{"RS arriba", "keybind_rstick_up", "Up"}, Binding{"RS abajo", "keybind_rstick_down", "Down"},
      Binding{"RS izquierda", "keybind_rstick_left", "Left"}, Binding{"RS derecha", "keybind_rstick_right", "Right"},
      Binding{"Clic RS", "keybind_rstick_press", "K"},
      Binding{"Cruceta arriba", "keybind_dpad_up", "Shift+Up"},
      Binding{"Cruceta abajo", "keybind_dpad_down", "Shift+Down"},
      Binding{"Cruceta izquierda", "keybind_dpad_left", "Shift+Left"},
      Binding{"Cruceta derecha", "keybind_dpad_right", "Shift+Right"}};

  void DrawSettings(const ImGuiViewport& viewport) {
    ImGui::SetNextWindowPos(viewport.GetCenter(), ImGuiCond_Always, ImVec2(.5f, .5f));
    ImGui::SetNextWindowSize(ImVec2(viewport.Size.x * .57f, viewport.Size.y * .68f), ImGuiCond_Always);
    ImGui::SetNextWindowBgAlpha(.98f);
    if (ImGui::Begin("AJUSTES PC###graw-pc-settings", &open_, ImGuiWindowFlags_NoCollapse | ImGuiWindowFlags_NoSavedSettings |
                                           ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoMove)) {
      if (ImGui::BeginTabBar("##graw-settings-tabs")) {
        if (ImGui::BeginTabItem("Pantalla e idioma")) {
          ImGui::Checkbox("Pantalla completa", &fullscreen_);
          ImGui::Combo("Resolución", &size_, kSizeNames, IM_ARRAYSIZE(kSizeNames));
          ImGui::Combo("Idioma del juego", &language_, kLanguages, IM_ARRAYSIZE(kLanguages));
          ImGui::Spacing();
          ImGui::TextWrapped("La resolución del juego y el idioma se aplican al reiniciar.");
          ImGui::EndTabItem();
        }
        if (ImGui::BeginTabItem("Controles")) {
          ImGui::Checkbox("Ratón como stick derecho", &mouse_);
          ImGui::SameLine();
          if (ImGui::Button("Restaurar layout GRFS")) {
            mouse_ = false;
            for (size_t i = 0; i < kBindings.size(); ++i) bindings_[i] = kBindings[i].grfs;
          }
          ImGui::TextWrapped("Separa las teclas alternativas con comas.");
          ImGui::BeginChild("##graw-controls", ImVec2(0, -ImGui::GetFrameHeightWithSpacing() * 3));
          for (size_t i = 0; i < kBindings.size(); ++i) {
            std::array<char, 128> buffer{};
            bindings_[i].copy(buffer.data(), buffer.size() - 1);
            if (ImGui::InputText(kBindings[i].label, buffer.data(), buffer.size())) bindings_[i] = buffer.data();
          }
          ImGui::EndChild();
          ImGui::EndTabItem();
        }
        ImGui::EndTabBar();
      }
      ImGui::Spacing();
      if (ImGui::Button("Guardar ajustes") && Save()) message_ = "Ajustes guardados.";
      ImGui::SameLine();
      if (ImGui::Button("Guardar y reiniciar") && Save() && !restart_()) {
        message_ = "Ajustes guardados. No se pudo reiniciar.";
      }
      ImGui::SameLine();
      if (ImGui::Button("Cerrar")) open_ = false;
      if (!message_.empty()) ImGui::TextWrapped("%s", message_.c_str());
    }
    ImGui::End();
  }

  bool Save() {
    const auto [width, height] = kSizes[size_];
    toml::table config{
        {"fullscreen", fullscreen_}, {"window_width", width}, {"window_height", height},
        {"video_mode_width", width}, {"video_mode_height", height},
        {"user_language", kLanguageIds[language_]}, {"mnk_mouse", mouse_}};
    for (size_t i = 0; i < kBindings.size(); ++i) config.insert(kBindings[i].flag, bindings_[i]);
    std::error_code error;
    std::filesystem::create_directories(config_path_.parent_path(), error);
    auto temporary = config_path_;
    temporary += ".tmp";
    std::ofstream output(temporary, std::ios::trunc);
    output << config << '\n';
    output.close();
    if (output) std::filesystem::rename(temporary, config_path_, error);
    if (!output || error) {
      message_ = "No se pudieron guardar los ajustes.";
      return false;
    }
    saved_size_ = size_;
    saved_language_ = language_;
    rex::cvar::SetFlagByName("fullscreen", fullscreen_ ? "true" : "false");
    rex::cvar::SetFlagByName("window_width", std::to_string(width));
    rex::cvar::SetFlagByName("window_height", std::to_string(height));
    rex::cvar::SetFlagByName("mnk_mouse", mouse_ ? "true" : "false");
    for (size_t i = 0; i < kBindings.size(); ++i) {
      rex::cvar::SetFlagByName(kBindings[i].flag, bindings_[i]);
    }
    return true;
  }

  std::filesystem::path config_path_;
  std::function<bool()> restart_;
  bool show_button_;
  bool open_ = false;
  bool fullscreen_ = true;
  bool mouse_ = false;
  int size_ = 0;
  int language_ = 0;
  int saved_size_ = -1;
  int saved_language_ = -1;
  std::array<std::string, kBindings.size()> bindings_{};
  std::string message_;
};
}  // namespace graw::ui
