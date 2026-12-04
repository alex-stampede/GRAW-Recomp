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

#include "pc_options_text.h"

namespace graw::ui {

extern std::atomic<bool> press_start_visible;

class PcOptions final : public rex::ui::ImGuiDialog {
 public:
  PcOptions(rex::ui::ImGuiDrawer* drawer, std::filesystem::path config_path,
            std::function<bool()> restart, bool show_button)
      : ImGuiDialog(drawer), config_path_(std::move(config_path)),
        restart_(std::move(restart)), show_button_(show_button) {
    const auto language = rex::cvar::GetFlagByName("user_language");
    for (int i = 0; i < int(pc_text::kLocales.size()); ++i) {
      if (language == std::to_string(pc_text::kLocales[i].id)) saved_language_ = i;
    }
    language_ = saved_language_;
  }

  void Toggle() {
    if (open_) {
      open_ = false;
      return;
    }
    const auto width = rex::cvar::GetFlagByName("video_mode_width");
    for (int i = 0; i < int(kSizes.size()); ++i) {
      if (width == std::to_string(kSizes[i][0])) size_ = i;
    }
    if (saved_size_ >= 0) size_ = saved_size_;
    language_ = saved_language_;
    fullscreen_ = rex::cvar::Query<bool>("fullscreen");
    mouse_ = rex::cvar::Query<bool>("mnk_mouse");
    for (size_t i = 0; i < kBindings.size(); ++i) {
      bindings_[i] = rex::cvar::GetFlagByName(kBindings[i].flag);
    }
    message_ = Label::kCount;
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
      if (ImGui::Button((std::string(pc_text::Get(saved_language_, Label::kShortcut)) + "###shortcut").c_str())) Toggle();
      ImGui::PopStyleColor();
      ImGui::End();
    }
    if (open_) DrawSettings(*viewport);
    ImGui::PopStyleVar(3);
    ImGui::PopStyleColor(IM_ARRAYSIZE(colors));
  }

 private:
  using Label = pc_text::Label;

  struct Binding { Label label; const char* flag; const char* grfs; };
  static constexpr std::array<std::array<int, 2>, 4> kSizes{{
      {1280, 720}, {1920, 1080}, {2560, 1440}, {3840, 2160}}};
  static constexpr const char* kSizeNames[] = {"720p", "1080p", "1440p", "2160p"};
  static constexpr std::array kBindings{
      Binding{Label::kConfirm, "keybind_a", "Semicolon,Space"},
      Binding{Label::kBack, "keybind_b", "Quote,Backspace"},
      Binding{Label::kX, "keybind_x", "L"}, Binding{Label::kY, "keybind_y", "P"},
      Binding{Label::kLT, "keybind_left_trigger", "Q,I"}, Binding{Label::kRT, "keybind_right_trigger", "E,O"},
      Binding{Label::kLB, "keybind_left_shoulder", "1"}, Binding{Label::kRB, "keybind_right_shoulder", "3"},
      Binding{Label::kStart, "keybind_start", "X,Return"}, Binding{Label::kSelect, "keybind_back", "Z,Tab"},
      Binding{Label::kLeftUp, "keybind_lstick_up", "W"}, Binding{Label::kLeftDown, "keybind_lstick_down", "S"},
      Binding{Label::kLeftLeft, "keybind_lstick_left", "A"}, Binding{Label::kLeftRight, "keybind_lstick_right", "D"},
      Binding{Label::kLeftPress, "keybind_lstick_press", "F"},
      Binding{Label::kRightUp, "keybind_rstick_up", "Up"}, Binding{Label::kRightDown, "keybind_rstick_down", "Down"},
      Binding{Label::kRightLeft, "keybind_rstick_left", "Left"}, Binding{Label::kRightRight, "keybind_rstick_right", "Right"},
      Binding{Label::kRightPress, "keybind_rstick_press", "K"},
      Binding{Label::kDpadUp, "keybind_dpad_up", "Shift+Up"},
      Binding{Label::kDpadDown, "keybind_dpad_down", "Shift+Down"},
      Binding{Label::kDpadLeft, "keybind_dpad_left", "Shift+Left"},
      Binding{Label::kDpadRight, "keybind_dpad_right", "Shift+Right"}};

  const char* Text(Label label) const { return pc_text::Get(language_, label); }

  std::string Widget(Label label, const char* id) const {
    return std::string(Text(label)) + "###" + id;
  }

  void DrawSettings(const ImGuiViewport& viewport) {
    ImGui::SetNextWindowPos(viewport.GetCenter(), ImGuiCond_Always, ImVec2(.5f, .5f));
    ImGui::SetNextWindowSize(ImVec2(viewport.Size.x * .74f, viewport.Size.y * .68f), ImGuiCond_Always);
    ImGui::SetNextWindowBgAlpha(.98f);
    if (ImGui::Begin(Widget(Label::kTitle, "graw-pc-settings").c_str(), &open_, ImGuiWindowFlags_NoCollapse | ImGuiWindowFlags_NoSavedSettings |
                                           ImGuiWindowFlags_NoResize | ImGuiWindowFlags_NoMove)) {
      if (ImGui::BeginTabBar("##graw-settings-tabs")) {
        if (ImGui::BeginTabItem(Widget(Label::kDisplay, "display").c_str())) {
          ImGui::Checkbox(Widget(Label::kFullscreen, "fullscreen").c_str(), &fullscreen_);
          ImGui::Combo(Widget(Label::kResolution, "resolution").c_str(), &size_, kSizeNames, IM_ARRAYSIZE(kSizeNames));
          if (ImGui::BeginCombo(Widget(Label::kLanguage, "language").c_str(),
                                pc_text::kLocales[language_].name)) {
            for (int i = 0; i < int(pc_text::kLocales.size()); ++i) {
              if (ImGui::Selectable(pc_text::kLocales[i].name, language_ == i)) language_ = i;
            }
            ImGui::EndCombo();
          }
          ImGui::Spacing();
          ImGui::TextWrapped("%s", Text(Label::kRestartHint));
          ImGui::EndTabItem();
        }
        if (ImGui::BeginTabItem(Widget(Label::kControls, "controls").c_str())) {
          ImGui::Checkbox(Widget(Label::kMouse, "mouse").c_str(), &mouse_);
          ImGui::SameLine();
          if (ImGui::Button(Widget(Label::kPreset, "preset").c_str())) {
            mouse_ = false;
            for (size_t i = 0; i < kBindings.size(); ++i) bindings_[i] = kBindings[i].grfs;
          }
          ImGui::TextWrapped("%s", Text(Label::kKeyHint));
          ImGui::BeginChild("##graw-controls", ImVec2(0, -ImGui::GetFrameHeightWithSpacing() * 3));
          for (size_t i = 0; i < kBindings.size(); ++i) {
            std::array<char, 128> buffer{};
            bindings_[i].copy(buffer.data(), buffer.size() - 1);
            if (ImGui::InputText(Widget(kBindings[i].label, kBindings[i].flag).c_str(), buffer.data(), buffer.size())) bindings_[i] = buffer.data();
          }
          ImGui::EndChild();
          ImGui::EndTabItem();
        }
        ImGui::EndTabBar();
      }
      ImGui::Spacing();
      if (ImGui::Button(Widget(Label::kSave, "save").c_str()) && Save()) message_ = Label::kSaved;
      ImGui::SameLine();
      if (ImGui::Button(Widget(Label::kRestart, "restart").c_str()) && Save() && !restart_()) {
        message_ = Label::kRestartFailed;
      }
      ImGui::SameLine();
      if (ImGui::Button(Widget(Label::kClose, "close").c_str())) open_ = false;
      if (message_ != Label::kCount) ImGui::TextWrapped("%s", Text(message_));
    }
    ImGui::End();
  }

  bool Save() {
    const auto [width, height] = kSizes[size_];
    toml::table config{
        {"fullscreen", fullscreen_}, {"window_width", width}, {"window_height", height},
        {"video_mode_width", width}, {"video_mode_height", height},
        {"user_language", pc_text::kLocales[language_].id}, {"mnk_mouse", mouse_}};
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
      message_ = Label::kSaveFailed;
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
  int saved_language_ = 0;
  std::array<std::string, kBindings.size()> bindings_{};
  Label message_ = Label::kCount;
};
}  // namespace graw::ui
