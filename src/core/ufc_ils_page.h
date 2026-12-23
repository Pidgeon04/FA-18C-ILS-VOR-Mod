// CF-188 UFC VOR/ILS page: the state machine behind the UFC overlay.
//
// The cockpit Lua device routes the UFC buttons here first. While the page is
// closed every press is handed back to the stock UFC untouched, except the ILS
// function button, which opens this page. While it is open the page owns the
// option buttons and the keypad.
//
// Pure C++ so it can be unit tested without DCS.
#pragma once

#include <array>
#include <string>

namespace cf188 {

enum class UfcButton {
    FuncAP, FuncIFF, FuncTCN, FuncILS, FuncDL, FuncBCN, FuncOnOff,
    Opt1, Opt2, Opt3, Opt4, Opt5,
    Key0, Key1, Key2, Key3, Key4, Key5, Key6, Key7, Key8, Key9,
    Clear, Enter,
    Count
};

// Parse/format button names used across the Lua boundary ("ILS", "OPT1", "KEY7", "CLR", ...).
bool ufc_button_from_name(const std::string& name, UfcButton& out);
const char* ufc_button_name(UfcButton b);

// The AN/ARN-514 works as a VOR or as an ILS receiver, never both.
enum class NavMode { Vor, Ils };

enum class UfcRequest { None, TogglePower, SelectMode, Tune, SetCourse, GoToWaypoint };  // SelectMode: mode() changed

struct UfcPressResult {
    bool forward = false;                     // send a press to the stock UFC
    UfcButton forward_button = UfcButton::Count;  // which button to send (may differ from the one pressed)
    UfcRequest request = UfcRequest::None;    // action for the ILS receiver
    double tune_hz = 0.0;                     // for UfcRequest::Tune, in the selected mode
    int course_deg = 0;                       // for UfcRequest::SetCourse, 0..359
    int waypoint = 0;                         // for UfcRequest::GoToWaypoint, 0..59
};

// What the receiver is doing, for the display.
struct UfcReceiverStatus {
    bool powered = false;
    bool station_found = false;
    double tuned_hz = 0.0;
    std::string ident;
};

struct UfcDisplay {
    bool active = false;
    bool entering = false;                // a frequency is being typed
    std::array<std::string, 5> option{};  // 4-character option windows
    std::array<bool, 5> cue{};            // ':' cueing next to each option
    std::string scratch_left1;            // left alphanumeric character
    std::string scratch_left2;            // second alphanumeric character
    std::string scratch_number;           // numeric field, right aligned
};

class UfcIlsPage {
public:
    UfcPressResult press(UfcButton button);
    // Runs the ERROR and confirmation timers. True: it closed the page, 30 s after the last press.
    bool tick(double dt);
    UfcDisplay display(const UfcReceiverStatus& status) const;

    // Number entries, opened by holding a cockpit control: the course switch, or WYPT on the
    // HSI DATA page. They look like the stock CSEL: the name at option 5 and an empty
    // scratchpad until something is typed. They cover whatever the UFC showed, and ENT goes
    // back to that. The course blinks first.
    void open_course() { open_entry(Entry::Course); }
    void open_waypoint() { open_entry(Entry::Waypoint); }
    bool course_open() const { return entry_ == Entry::Course && !entry_done(); }
    bool waypoint_open() const { return entry_ == Entry::Waypoint; }
    // Gives the UFC back to the stock avionics, e.g. for their own course entry.
    void close();

    NavMode mode() const { return mode_; }
    bool active() const { return active_ || entry_ != Entry::None; }
    bool entering_frequency() const { return entering_ && !course_field_; }
    bool entering_ils_course() const { return entering_ && course_field_; }

    // ILS command steering, as on the F-16's T-ILS page: the inbound course (-1 until set; a
    // new frequency clears it) and the CMD STRG switch. Optional, as the real Hornet doesn't have
    // it: without it the page has no CRS and STRG, and doesn't ask for a course.
    void set_steering_installed(bool installed) { steering_installed_ = installed; }
    int ils_course() const { return ils_course_; }
    // The same course set on the HSI, with the course switch or as CSEL.
    void set_ils_course(int degrees) { ils_course_ = ((degrees % 360) + 360) % 360; }
    bool steering_on() const { return steering_installed_ && steering_; }
    const std::string& digits() const { return digits_; }

    // "11030" -> 110.30 MHz, "1103" -> 110.3 MHz. Returns false if it isn't
    // valid for the mode. Both use 50 kHz steps; ILS localizers have odd tenths from 108.10
    // to 111.95 MHz, VORs even tenths up to 111.85 and everything from 112.00 to 117.95.
    static bool parse_frequency(const std::string& digits, NavMode mode, double& hz_out);

private:
    enum class Entry { None, Course, Waypoint };

    void open_entry(Entry entry);
    void close_entry();
    bool entry_done() const { return entry_ != Entry::None && confirm_time_left_ > 0.0; }  // only blinks
    UfcPressResult press_entry(UfcButton button);
    void show_error();
    std::string error_text() const;  // flashes
    void confirm(const std::string& value);
    std::string confirmation() const;  // what the scratchpad shows meanwhile

    NavMode mode_ = NavMode::Ils;
    bool active_ = false;
    bool entering_ = false;
    bool course_field_ = false;  // what is typed is the ILS course, not a frequency
    int ils_course_ = -1;
    double ils_hz_ = 0.0;        // the frequency that course belongs to
    bool steering_installed_ = false;
    bool steering_ = true;
    Entry entry_ = Entry::None;
    std::string digits_;
    double error_time_left_ = 0.0;
    std::string confirmed_;        // the number ENT took: blinks, then shows for a moment
    double confirm_time_left_ = 0.0;
    double idle_ = 0.0;  // s since the last press
};

}  // namespace cf188
