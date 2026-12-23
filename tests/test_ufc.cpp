// Unit tests for the UFC ILS page state machine.
#include <cmath>
#include <cstdio>
#include <string>

#include "../src/core/ufc_ils_page.h"

using namespace cf188;

static int g_failures = 0;
#define CHECK(cond)                                                       \
    do {                                                                  \
        if (!(cond)) {                                                    \
            std::printf("FAIL %s:%d  %s\n", __FILE__, __LINE__, #cond);   \
            ++g_failures;                                                 \
        }                                                                 \
    } while (0)

static void type(UfcIlsPage& p, const char* digits) {
    for (const char* c = digits; *c; ++c)
        p.press(static_cast<UfcButton>(static_cast<int>(UfcButton::Key0) + (*c - '0')));
}

int main() {
    // Closed page: everything passes through except ILS.
    {
        UfcIlsPage p;
        auto r = p.press(UfcButton::Key5);
        CHECK(r.forward && r.forward_button == UfcButton::Key5);
        r = p.press(UfcButton::FuncTCN);
        CHECK(r.forward && r.forward_button == UfcButton::FuncTCN);
        CHECK(!p.active());

        r = p.press(UfcButton::FuncILS);
        CHECK(!r.forward);
        CHECK(p.active());
    }

    // ILS again closes without touching the stock UFC.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        auto r = p.press(UfcButton::FuncILS);
        CHECK(!r.forward && !p.active());
    }

    // Another function button closes the page and is passed on.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        auto r = p.press(UfcButton::FuncBCN);
        CHECK(r.forward && r.forward_button == UfcButton::FuncBCN && !p.active());
    }

    // Option 5 (ICLS) closes and opens the stock ICLS page.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        auto r = p.press(UfcButton::Opt5);
        CHECK(r.forward && r.forward_button == UfcButton::FuncILS && !p.active());
    }

    // Frequency entry: ILS option, 11030, ENT -> tune 110.30 MHz.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt2);
        CHECK(p.entering_frequency());
        type(p, "11030");
        CHECK(p.digits() == "11030");
        auto r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::Tune);
        CHECK(std::fabs(r.tune_hz - 110300000.0) < 1.0);
        CHECK(!p.entering_frequency());
        CHECK(p.active());
    }

    // Digits are hundredths of a MHz (right-to-left stacking, fixed point): 10950 -> 109.50.
    {
        double hz = 0;
        CHECK(UfcIlsPage::parse_frequency("10950", NavMode::Ils, hz) && std::fabs(hz - 109500000.0) < 1.0);
        // Trailing zeros may be left out, leading digits may not.
        CHECK(UfcIlsPage::parse_frequency("1095", NavMode::Ils, hz) && std::fabs(hz - 109500000.0) < 1.0);
        CHECK(!UfcIlsPage::parse_frequency("1", NavMode::Ils, hz));      // 100.00
        CHECK(!UfcIlsPage::parse_frequency("950", NavMode::Ils, hz));    // 950.00
        CHECK(!UfcIlsPage::parse_frequency("111", NavMode::Ils, hz));    // 111.00: a VOR frequency
        CHECK(!UfcIlsPage::parse_frequency("", NavMode::Ils, hz));
        CHECK(UfcIlsPage::parse_frequency("10815", NavMode::Ils, hz) && std::fabs(hz - 108150000.0) < 1.0);
        CHECK(!UfcIlsPage::parse_frequency("11225", NavMode::Ils, hz));  // above the ILS band
        CHECK(!UfcIlsPage::parse_frequency("10812", NavMode::Ils, hz));  // not on a 50 kHz step
        CHECK(!UfcIlsPage::parse_frequency("107", NavMode::Ils, hz));
        CHECK(!UfcIlsPage::parse_frequency("11020", NavMode::Ils, hz));  // even tenth: a VOR frequency
        CHECK(!UfcIlsPage::parse_frequency("10800", NavMode::Ils, hz));
        CHECK(UfcIlsPage::parse_frequency("11195", NavMode::Ils, hz) && std::fabs(hz - 111950000.0) < 1.0);
    }

    // VOR: even tenths below 112 MHz, everything above.
    {
        double hz = 0;
        CHECK(UfcIlsPage::parse_frequency("11690", NavMode::Vor, hz) && std::fabs(hz - 116900000.0) < 1.0);
        CHECK(UfcIlsPage::parse_frequency("11020", NavMode::Vor, hz));
        CHECK(UfcIlsPage::parse_frequency("10800", NavMode::Vor, hz));
        CHECK(UfcIlsPage::parse_frequency("11795", NavMode::Vor, hz));
        CHECK(UfcIlsPage::parse_frequency("113", NavMode::Vor, hz) && std::fabs(hz - 113000000.0) < 1.0);
        CHECK(!UfcIlsPage::parse_frequency("11030", NavMode::Vor, hz));  // a localizer
        CHECK(!UfcIlsPage::parse_frequency("11800", NavMode::Vor, hz));
    }

    // Picking the other mode selects it and starts typing; picking it again changes nothing.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        CHECK(p.mode() == NavMode::Ils);
        auto r = p.press(UfcButton::Opt1);
        CHECK(r.request == UfcRequest::SelectMode && p.mode() == NavMode::Vor && p.entering_frequency());
        auto d = p.display({});
        CHECK(d.cue[0] && !d.cue[1]);
        type(p, "11690");
        r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::Tune && std::fabs(r.tune_hz - 116900000.0) < 1.0);
        r = p.press(UfcButton::Opt1);
        CHECK(r.request == UfcRequest::None && p.entering_frequency());
        r = p.press(UfcButton::Opt2);  // straight from typing a VOR to typing an ILS
        CHECK(r.request == UfcRequest::SelectMode && p.mode() == NavMode::Ils && p.entering_frequency());
        r = p.press(UfcButton::Opt2);
        CHECK(r.request == UfcRequest::None && p.entering_frequency());
    }

    // The last frequency stays: it shows until a digit is typed, and ENT or CLR go back to it.
    {
        UfcIlsPage p;
        UfcReceiverStatus s;
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt1);
        CHECK(p.display(s).scratch_number.empty());  // never tuned
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && p.display(s).scratch_number.empty());
        s.tuned_hz = 116900000.0;
        p.press(UfcButton::Opt1);
        CHECK(p.display(s).scratch_number == "116.90" && p.entering_frequency());
        type(p, "11");
        CHECK(p.display(s).scratch_number == "11");
        p.press(UfcButton::Clear);
        CHECK(p.active() && p.display(s).scratch_number == "116.90");
        auto r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::None && p.display(s).scratch_number == "116.90" && !p.entering_frequency());
    }

    // Course entry: opens over the stock UFC or our page and goes back to it.
    {
        for (const bool page_open : {false, true}) {
            UfcIlsPage p;
            if (page_open) p.press(UfcButton::FuncILS);
            UfcReceiverStatus s;
            p.open_course();
            auto d = p.display(s);
            CHECK(d.active && d.option[4] == "CSEL" && d.option[0].empty() && !d.cue[0] && !d.cue[4] && !d.entering);
            CHECK(d.scratch_number.empty() && d.scratch_left1.empty());
            type(p, "3601");
            CHECK(p.display(s).scratch_number == "360");
            auto r = p.press(UfcButton::Enter);
            CHECK(r.request == UfcRequest::SetCourse && r.course_deg == 0 && !r.forward);
            // The course blinks, then the entry closes by itself. That isn't a timeout.
            CHECK(!p.course_open() && p.display(s).option[4] == "CSEL" && p.display(s).scratch_number.empty());
            CHECK(!p.tick(0.3) && p.display(s).option[4] == "CSEL" && p.display(s).scratch_number == "000");
            CHECK(!p.tick(0.6) && p.active() == page_open);
            CHECK(page_open == (p.display(s).option[4] == "ICLS"));
            // A key during the blink goes where it would have gone after it.
            p.open_course();
            type(p, "90");
            p.press(UfcButton::Enter);
            CHECK(p.press(UfcButton::Key1).forward == !page_open && p.active() == page_open);
            // So does opening the entry again.
            p.open_course();
            type(p, "90");
            p.press(UfcButton::Enter);
            p.open_course();
            CHECK(p.course_open() && !p.tick(1.0) && p.course_open());
            p.close();
            if (page_open) p.press(UfcButton::FuncILS);

            p.open_course();
            type(p, "361");
            CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && p.display(s).scratch_number == "ERROR");
            CHECK(p.press(UfcButton::FuncOnOff).request == UfcRequest::None && p.course_open());
            p.press(UfcButton::Clear);
            CHECK(!p.course_open() && p.active() == page_open);

            p.open_course();
            CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && !p.course_open());
            p.open_course();
            r = p.press(UfcButton::FuncTCN);
            CHECK(r.forward && r.forward_button == UfcButton::FuncTCN && !p.active());
            p.open_course();
            CHECK(!p.press(UfcButton::FuncILS).forward && p.active() && !p.course_open());
        }
    }

    // Waypoint entry: like course entry, two digits, 0 to 59.
    {
        UfcIlsPage p;
        UfcReceiverStatus s;
        p.open_waypoint();
        auto d = p.display(s);
        CHECK(d.active && d.option[4] == "WYPT" && d.option[0].empty() && !d.cue[4] && d.scratch_number.empty());
        CHECK(p.waypoint_open() && !p.course_open());
        type(p, "259");
        CHECK(p.display(s).scratch_number == "25");
        auto r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::GoToWaypoint && r.waypoint == 25 && !r.forward && !p.active());
        p.open_waypoint();
        type(p, "60");
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && p.display(s).scratch_number == "ERROR");
        type(p, "0");
        r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::GoToWaypoint && r.waypoint == 0);
        p.open_waypoint();
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && !p.active());
    }

    // Bad entry shows ERROR, then clears after the timeout.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt2);
        type(p, "99999");
        auto r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::None);
        UfcReceiverStatus s;
        // It flashes three times, starting at once. The stations stay out of view meanwhile.
        s.tuned_hz = 110300000.0;
        for (int i = 0; i < 30; ++i) {
            CHECK(p.display(s).scratch_number == (i / 5 % 2 == 0 ? "ERROR" : ""));
            p.tick(0.05);
        }
        p.tick(0.05);
        CHECK(p.display(s).scratch_number == "110.30");
        s.tuned_hz = 0.0;
        p.tick(2.0);
        CHECK(p.display(s).scratch_number.empty());
        CHECK(p.entering_frequency());  // still in entry mode, can retype
    }

    // One press selects: ILS or VOR, ON/OFF in either order, and the frequency without selecting again.
    for (NavMode mode : {NavMode::Ils, NavMode::Vor}) {
        const char* digits = mode == NavMode::Ils ? "11030" : "11690";
        const double hz = mode == NavMode::Ils ? 110300000.0 : 116900000.0;
        for (bool select : {true, false}) {
            for (bool on_first : {true, false}) {
                UfcIlsPage p;
                p.press(UfcButton::FuncILS);
                if (select || mode == NavMode::Vor) p.press(mode == NavMode::Ils ? UfcButton::Opt2 : UfcButton::Opt1);
                if (!select) p.press(UfcButton::Enter);  // out of the entry: only the page is open
                if (on_first) CHECK(p.press(UfcButton::FuncOnOff).request == UfcRequest::TogglePower);
                type(p, on_first ? digits : std::string(digits, 2).c_str());
                if (!on_first) {
                    CHECK(p.press(UfcButton::FuncOnOff).request == UfcRequest::TogglePower);  // keeps what is typed
                    type(p, digits + 2);
                }
                auto r = p.press(UfcButton::Enter);
                CHECK(r.request == UfcRequest::Tune && std::fabs(r.tune_hz - hz) < 1.0 && p.mode() == mode);
                // And straight on to another one.
                type(p, digits);
                CHECK(p.press(UfcButton::Enter).request == UfcRequest::Tune);
            }
        }
    }

    // CLR clears digits, then the page.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        auto r = p.press(UfcButton::Key3);
        CHECK(!r.forward && p.digits() == "3" && p.entering_frequency());
        p.press(UfcButton::Opt2);
        type(p, "11");
        p.press(UfcButton::Clear);
        CHECK(p.digits().empty() && p.entering_frequency());
        r = p.press(UfcButton::Clear);
        CHECK(!p.active() && !p.entering_frequency() && r.forward && r.forward_button == UfcButton::Clear);
        p.press(UfcButton::FuncILS);
        CHECK(p.active());
        r = p.press(UfcButton::Clear);  // nothing typed: one press clears the page
        CHECK(!p.active() && r.forward);
    }

    // Max five digits.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt2);
        type(p, "1103055");
        CHECK(p.digits() == "11030");
    }

    // ENT blinks the accepted number, VOR too. The next key ends it.
    {
        UfcIlsPage p;
        UfcReceiverStatus s;
        s.tuned_hz = 116900000.0;
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt1);
        type(p, "11690");
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::Tune && p.display(s).scratch_number.empty());
        p.tick(0.3);
        CHECK(p.display(s).scratch_number == "116.90");
        p.press(UfcButton::Opt1);
        type(p, "11690");
        p.press(UfcButton::Enter);
        p.press(UfcButton::Opt1);
        CHECK(p.display(s).scratch_number == "116.90");
    }

    // ILS course and command steering: the course follows the frequency, and goes with it.
    {
        UfcIlsPage p;
        p.set_steering_installed(true);
        UfcReceiverStatus s;
        s.tuned_hz = 110300000.0;
        p.press(UfcButton::FuncILS);
        CHECK(p.ils_course() == -1 && p.steering_on());
        p.press(UfcButton::Opt2);
        type(p, "11030");
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::Tune && p.entering_ils_course());
        auto d = p.display(s);
        CHECK(d.cue[1] && d.cue[2] && !d.entering && d.scratch_number.empty());  // blinks
        p.tick(0.3);
        CHECK(p.display(s).scratch_number == "110.30");
        p.tick(0.6);
        CHECK(p.display(s).scratch_number.empty() && p.entering_ils_course());  // ready for the course
        type(p, "1261");
        CHECK(p.display(s).scratch_number == "126");
        auto r = p.press(UfcButton::Enter);
        CHECK(r.request == UfcRequest::SetCourse && r.course_deg == 126 && p.ils_course() == 126);
        CHECK(p.display(s).scratch_number.empty());
        p.tick(0.3);
        CHECK(p.display(s).scratch_number == "126");
        p.tick(0.6);
        d = p.display(s);
        CHECK(!p.entering_ils_course() && !d.cue[2] && d.scratch_number == "110.30");
        p.press(UfcButton::Opt3);  // shows it until something is typed; a bad one changes nothing
        CHECK(p.display(s).scratch_number == "126");
        type(p, "361");
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::None && p.display(s).scratch_number == "ERROR");
        CHECK(p.ils_course() == 126);
        type(p, "9");
        p.press(UfcButton::Enter);
        p.press(UfcButton::Opt3);
        CHECK(p.ils_course() == 9 && p.display(s).scratch_number == "009");
        p.press(UfcButton::Opt4);
        CHECK(!p.steering_on() && !p.display(s).cue[3] && p.entering_ils_course());
        p.press(UfcButton::Opt4);
        p.press(UfcButton::Opt2);
        type(p, "11030");
        p.press(UfcButton::Enter);
        CHECK(p.ils_course() == 9);  // the same frequency again
        p.press(UfcButton::Opt1);    // VOR has neither
        d = p.display(s);
        CHECK(d.option[2].empty() && d.option[3].empty() && !d.cue[3] && p.entering_frequency());
        p.press(UfcButton::Opt4);
        CHECK(p.steering_on());
        type(p, "11690");
        p.press(UfcButton::Enter);
        CHECK(!p.entering_ils_course() && p.ils_course() == 9);
        p.press(UfcButton::Opt2);
        type(p, "11110");
        p.press(UfcButton::Enter);
        CHECK(p.ils_course() == -1);  // another runway
    }

    // Without command steering: ENT on the frequency ends the entry, and options 3 and 4 are dead.
    {
        UfcIlsPage p;
        UfcReceiverStatus s{true, true, 110300000.0, "ILU"};
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt2);
        type(p, "11030");
        CHECK(p.press(UfcButton::Enter).request == UfcRequest::Tune && !p.entering_ils_course() && !p.entering_frequency());
        for (UfcButton unused : {UfcButton::Opt3, UfcButton::Opt4}) {
            const auto r = p.press(unused);
            CHECK(r.request == UfcRequest::None && !r.forward && !p.entering_ils_course() && !p.steering_on());
        }
        const auto d = p.display(s);
        CHECK(d.option[2].empty() && d.option[3].empty() && !d.cue[2] && !d.cue[3] && d.scratch_number == "110.30");
    }

    // Option requests.
    {
        UfcIlsPage p;
        p.press(UfcButton::FuncILS);
        auto r = p.press(UfcButton::FuncOnOff);  // like the stock ILS page
        CHECK(r.request == UfcRequest::TogglePower && !r.forward && p.active());
        for (UfcButton unused : {UfcButton::Opt3, UfcButton::Opt4}) {
            r = p.press(unused);
            CHECK(r.request == UfcRequest::None && !r.forward);
        }
    }

    // Display contents.
    {
        UfcIlsPage p;
        UfcReceiverStatus s{true, true, 110300000.0, "ILU"};
        CHECK(!p.display(s).active);
        p.press(UfcButton::FuncILS);
        auto d = p.display(s);
        CHECK(d.active);
        CHECK(d.option[0] == "VOR" && d.option[1] == "ILS" && d.option[4] == "ICLS");
        CHECK(d.option[2].empty() && d.option[3].empty());
        p.set_steering_installed(true);
        d = p.display(s);
        CHECK(d.option[2] == "CRS" && d.option[3] == "STRG");
        CHECK(!d.cue[0] && d.cue[1] && !d.cue[2] && d.cue[3] && !d.entering);
        CHECK(d.scratch_left1 == "O" && d.scratch_left2 == "N");
        CHECK(d.scratch_number == "110.30");
        p.press(UfcButton::Opt2);
        type(p, "108");
        d = p.display(s);
        CHECK(d.entering && d.scratch_number == "108" && d.scratch_left1 == "O");
        s.powered = false;
        CHECK(p.display(s).scratch_left1.empty());
        CHECK(p.display(s).cue[1]);              // off, but being tuned
        p.press(UfcButton::Clear);
        p.press(UfcButton::Enter);
        CHECK(!p.display(s).cue[0] && !p.display(s).cue[1]);  // off: no colon
    }

    // The page closes 30 s after the last press and keeps the mode; any press restarts the time.
    {
        UfcIlsPage p;
        p.tick(100.0);
        p.press(UfcButton::FuncILS);
        p.press(UfcButton::Opt1);
        p.tick(29.0);
        CHECK(p.active());
        p.press(UfcButton::Key1);
        p.tick(29.0);
        CHECK(p.active());
        p.open_course();
        p.tick(29.0);
        CHECK(p.course_open());
        CHECK(p.tick(1.1));
        CHECK(!p.active() && !p.course_open() && p.digits().empty() && p.mode() == NavMode::Vor);
        p.press(UfcButton::FuncILS);
        p.tick(1.0);
        CHECK(p.active());
    }

    // Name round trip.
    {
        UfcButton b;
        CHECK(ufc_button_from_name("ILS", b) && b == UfcButton::FuncILS);
        CHECK(ufc_button_from_name("KEY7", b) && b == UfcButton::Key7);
        CHECK(!ufc_button_from_name("NOPE", b));
        CHECK(std::string(ufc_button_name(UfcButton::Enter)) == "ENT");
    }

    if (g_failures == 0) std::printf("All UFC tests passed.\n");
    return g_failures == 0 ? 0 : 1;
}
