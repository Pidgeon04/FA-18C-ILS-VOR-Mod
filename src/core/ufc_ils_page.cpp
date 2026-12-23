#include "ufc_ils_page.h"

#include <cmath>
#include <cstdio>

namespace cf188 {
namespace {

constexpr const char* kNames[] = {
    "AP", "IFF", "TCN", "ILS", "DL", "BCN", "ONOFF",
    "OPT1", "OPT2", "OPT3", "OPT4", "OPT5",
    "KEY0", "KEY1", "KEY2", "KEY3", "KEY4", "KEY5", "KEY6", "KEY7", "KEY8", "KEY9",
    "CLR", "ENT",
};
static_assert(sizeof(kNames) / sizeof(kNames[0]) == static_cast<int>(UfcButton::Count),
              "button name table out of sync");

constexpr double kErrorDisplaySeconds = 1.5;
// How fast it flashes is our own choice: on and off for this long each.
constexpr double kErrorFlashSeconds = 0.25;
// ENT blinks the number once, as on the stock pages. How long DCS does it isn't known.
constexpr double kBlinkSeconds = 0.25;
constexpr double kConfirmSeconds = 0.75;  // with the blink; then the page goes on, e.g. to CRS
constexpr double kTimeoutSeconds = 30.0;  // the UFC's own timer, NATOPS (Sept 2008) 24.1.3.15
constexpr std::size_t kMaxDigits = 5;
constexpr std::size_t kCourseDigits = 3;
constexpr std::size_t kWaypointDigits = 2;
constexpr int kLastWaypoint = 59;

bool is_function(UfcButton b) {
    return b >= UfcButton::FuncAP && b <= UfcButton::FuncOnOff;
}

bool is_key(UfcButton b, int& digit) {
    if (b >= UfcButton::Key0 && b <= UfcButton::Key9) {
        digit = static_cast<int>(b) - static_cast<int>(UfcButton::Key0);
        return true;
    }
    return false;
}

std::string frequency_text(double hz) {
    char buf[16];
    std::snprintf(buf, sizeof(buf), "%.2f", hz / 1e6);
    return buf;
}

std::string course_text(int degrees) {
    char buf[16];
    std::snprintf(buf, sizeof(buf), "%03d", degrees);
    return buf;
}

UfcPressResult forward(UfcButton b) {
    UfcPressResult r;
    r.forward = true;
    r.forward_button = b;
    return r;
}

}  // namespace

bool ufc_button_from_name(const std::string& name, UfcButton& out) {
    for (int i = 0; i < static_cast<int>(UfcButton::Count); ++i) {
        if (name == kNames[i]) {
            out = static_cast<UfcButton>(i);
            return true;
        }
    }
    return false;
}

const char* ufc_button_name(UfcButton b) {
    const int i = static_cast<int>(b);
    return (i >= 0 && i < static_cast<int>(UfcButton::Count)) ? kNames[i] : "";
}

bool UfcIlsPage::parse_frequency(const std::string& digits, NavMode mode, double& hz_out) {
    // Digits stack in from the right like the stock UFC, with the point fixed
    // before the last two: "10815" = 108.15 MHz. As on the real CF-18, trailing
    // zeros may be left out: "1103" = 110.30. That is never ambiguous, because
    // fewer than five digits can't reach the band by themselves.
    if (digits.empty() || digits.size() > kMaxDigits) return false;
    long value = 0;
    for (char c : digits) {
        if (c < '0' || c > '9') return false;
        value = value * 10 + (c - '0');
    }
    for (std::size_t i = digits.size(); i < kMaxDigits; ++i) value *= 10;
    const long khz = value * 10;  // hundredths of MHz -> kHz
    if (khz < 108000 || khz > 117950 || khz % 50 != 0) return false;
    // Below 112 MHz the two share the band: odd tenths are localizers, even ones VORs.
    const bool localizer = khz < 112000 && (khz / 100) % 2 == 1;
    if (localizer != (mode == NavMode::Ils)) return false;
    hz_out = static_cast<double>(khz) * 1000.0;
    return true;
}

void UfcIlsPage::close() {
    active_ = false;
    entering_ = false;
    close_entry();
}

void UfcIlsPage::show_error() {
    error_time_left_ = kErrorDisplaySeconds;
    digits_.clear();
}

std::string UfcIlsPage::error_text() const {
    const int phase = static_cast<int>((kErrorDisplaySeconds - error_time_left_) / kErrorFlashSeconds + 1e-6);
    return phase % 2 == 0 ? "ERROR" : "";
}

void UfcIlsPage::confirm(const std::string& value) {
    confirmed_ = value;
    confirm_time_left_ = kConfirmSeconds;
}

std::string UfcIlsPage::confirmation() const {
    return confirm_time_left_ > kConfirmSeconds - kBlinkSeconds ? "" : confirmed_;
}

void UfcIlsPage::open_entry(Entry entry) {
    entry_ = entry;
    idle_ = 0.0;
    entering_ = false;
    digits_.clear();
    error_time_left_ = 0.0;
    confirm_time_left_ = 0.0;
}

void UfcIlsPage::close_entry() {
    entry_ = Entry::None;
    digits_.clear();
    error_time_left_ = 0.0;
    confirm_time_left_ = 0.0;
}

UfcPressResult UfcIlsPage::press_entry(UfcButton b) {
    const bool course = entry_ == Entry::Course;
    UfcPressResult r;
    int digit = 0;
    if (is_key(b, digit)) {
        error_time_left_ = 0.0;
        if (digits_.size() < (course ? kCourseDigits : kWaypointDigits)) digits_.push_back(static_cast<char>('0' + digit));
    } else if (b == UfcButton::Clear) {
        if (digits_.empty()) {
            close_entry();
        } else {
            digits_.clear();
        }
        error_time_left_ = 0.0;
    } else if (b == UfcButton::Enter) {
        int value = 0;
        for (char c : digits_) value = value * 10 + (c - '0');
        if (value > (course ? 360 : kLastWaypoint)) {
            show_error();
            return r;
        }
        if (!digits_.empty() && course) {
            r.request = UfcRequest::SetCourse;
            r.course_deg = value % 360;
            digits_.clear();
            confirm(course_text(r.course_deg));  // tick() closes the entry
            return r;
        } else if (!digits_.empty()) {
            r.request = UfcRequest::GoToWaypoint;
            r.waypoint = value;
        }
        close_entry();  // ENT with nothing typed changes nothing
    }
    return r;
}

UfcPressResult UfcIlsPage::press(UfcButton b) {
    idle_ = 0.0;
    if (entry_done()) close_entry();
    confirm_time_left_ = 0.0;
    if (entry_ != Entry::None) {
        if (b == UfcButton::FuncILS) {  // back to the VOR/ILS page
            close();
            active_ = true;
            return {};
        }
        if (!is_function(b) || b == UfcButton::FuncOnOff) return press_entry(b);
        close();
        return forward(b);
    }
    if (!active_) {
        if (b == UfcButton::FuncILS) {
            active_ = true;
            return {};
        }
        return forward(b);
    }

    // Page is open.
    if (b == UfcButton::FuncILS) {
        close();
        return {};
    }
    if (b == UfcButton::FuncOnOff) {
        // Switches the receiver shown on the page, as on the stock ILS page.
        UfcPressResult r;
        r.request = UfcRequest::TogglePower;
        return r;
    }
    if (is_function(b)) {
        // Another function page: hand the UFC back to the stock avionics.
        close();
        return forward(b);
    }

    UfcPressResult r;
    int digit = 0;
    switch (b) {
        case UfcButton::Opt1:
        case UfcButton::Opt2: {
            // VOR / ILS: select it. Its last frequency shows until a new one is typed.
            const NavMode picked = b == UfcButton::Opt1 ? NavMode::Vor : NavMode::Ils;
            entering_ = true;
            course_field_ = false;
            if (picked != mode_) {
                mode_ = picked;
                r.request = UfcRequest::SelectMode;
            }
            digits_.clear();
            error_time_left_ = 0.0;
            break;
        }
        case UfcButton::Opt3:
            // CRS: type the inbound course.
            if (mode_ != NavMode::Ils || !steering_installed_) break;
            entering_ = true;
            course_field_ = true;
            digits_.clear();
            error_time_left_ = 0.0;
            break;
        case UfcButton::Opt4:
            // STRG: command steering on or off.
            if (mode_ == NavMode::Ils && steering_installed_) steering_ = !steering_;
            break;
        case UfcButton::Opt5:
            // ICLS: close our page and open the stock ICLS page.
            close();
            return forward(UfcButton::FuncILS);
        case UfcButton::Clear:
            // As on the stock pages: first what was typed, then the page. CLR goes on to the
            // stock UFC, so that a stock page left open behind ours clears as well.
            if (digits_.empty() && error_time_left_ <= 0.0) {
                close();
                return forward(b);
            }
            digits_.clear();
            error_time_left_ = 0.0;
            break;
        case UfcButton::Enter:
            if (digits_.empty()) {
                entering_ = false;  // nothing typed: keep the frequency
            } else if (entering_ils_course()) {
                const int course = std::stoi(digits_);  // three digits at most
                if (course <= 360) {
                    ils_course_ = course % 360;
                    r.request = UfcRequest::SetCourse;
                    r.course_deg = ils_course_;
                    entering_ = false;
                    digits_.clear();
                    confirm(course_text(ils_course_));
                } else {
                    show_error();
                }
            } else if (entering_) {
                double hz = 0.0;
                if (parse_frequency(digits_, mode_, hz)) {
                    r.request = UfcRequest::Tune;
                    r.tune_hz = hz;
                    // The course comes next, as on the F-16. A VOR has its own, on the HSI.
                    entering_ = course_field_ = mode_ == NavMode::Ils && steering_installed_;
                    if (entering_ && std::fabs(hz - ils_hz_) > 1000.0) {
                        ils_hz_ = hz;
                        ils_course_ = -1;
                    }
                    digits_.clear();
                    confirm(frequency_text(hz));
                } else {
                    show_error();
                }
            }
            break;
        default:
            if (is_key(b, digit)) {
                if (!entering_) {
                    // Typing tunes the selected receiver, without pressing VOR or ILS again.
                    entering_ = true;
                    course_field_ = false;
                }
                error_time_left_ = 0.0;
                if (digits_.size() < (course_field_ ? kCourseDigits : kMaxDigits)) digits_.push_back(static_cast<char>('0' + digit));
            }
            break;
    }
    return r;
}

bool UfcIlsPage::tick(double dt) {
    idle_ = active() ? idle_ + dt : 0.0;
    const bool timed_out = idle_ >= kTimeoutSeconds;
    if (timed_out) close();
    if (confirm_time_left_ > 0.0) {
        const bool entry = entry_done();
        confirm_time_left_ -= dt;
        if (entry && confirm_time_left_ <= 0.0) close_entry();
    }
    if (error_time_left_ > 0.0) {
        error_time_left_ -= dt;
        if (error_time_left_ < 0.0) error_time_left_ = 0.0;
    }
    return timed_out;
}

UfcDisplay UfcIlsPage::display(const UfcReceiverStatus& s) const {
    UfcDisplay d;
    d.active = active();
    if (!d.active) return d;

    if (entry_ != Entry::None) {
        d.option[4] = entry_ == Entry::Course ? "CSEL" : "WYPT";
        d.scratch_number = error_time_left_ > 0.0 ? error_text() : entry_done() ? confirmation() : digits_;
        return d;
    }

    // Laid out like the real CF-18 page: 1 = VOR, 2 = ILS, and ':' marks the selected one
    // once it is in use: on, or being tuned. ICLS is our addition, to reach the stock
    // carrier ILS page, and so are the F-16's CRS and CMD STRG, which are optional.
    const bool ils = mode_ == NavMode::Ils;
    const bool steering = ils && steering_installed_;
    d.option = {"VOR", "ILS", steering ? "CRS" : "", steering ? "STRG" : "", "ICLS"};
    const bool in_use = s.powered || entering_;
    d.cue = {in_use && mode_ == NavMode::Vor, in_use && ils, entering_ils_course(), steering && steering_, false};
    d.entering = entering_frequency();

    if (error_time_left_ > 0.0) {
        d.entering = false;  // no typing frame: its point would show between the flashes
        d.scratch_number = error_text();
        return d;
    }
    if (s.powered) {
        d.scratch_left1 = "O";
        d.scratch_left2 = "N";
    }
    if (confirm_time_left_ > 0.0) {
        d.scratch_number = confirmation();
        return d;
    }
    if (entering_ils_course()) {
        d.scratch_number = !digits_.empty() ? digits_ : ils_course_ >= 0 ? course_text(ils_course_) : "";
        return d;
    }
    if (entering_ && (!digits_.empty() || s.tuned_hz <= 0.0)) {
        d.scratch_number = digits_;
        return d;
    }
    if (s.tuned_hz > 0.0) {
        d.scratch_number = frequency_text(s.tuned_hz);
    }
    return d;
}

}  // namespace cf188
