// Unit tests for the ILS receiver geometry. No framework: run the binary,
// exit code 0 means every check passed.
//
// The station is Batumi RWY 13 as it appears in Mods/terrains/Caucasus/Beacons.lua.
#include <cmath>
#include <cstdio>

#include "../src/core/ils_receiver.h"

using namespace cf188;

static int g_failures = 0;
#define CHECK(cond)                                                       \
    do {                                                                  \
        if (!(cond)) {                                                    \
            std::printf("FAIL %s:%d  %s\n", __FILE__, __LINE__, #cond);   \
            ++g_failures;                                                 \
        }                                                                 \
    } while (0)
#define CHECK_NEAR(a, b, tol) CHECK(std::fabs((a) - (b)) <= (tol))

static IlsStation batumi() {
    IlsStation s;
    s.ident = "ILU";
    s.name = "Batumi";
    s.frequency_hz = 110300000.0;
    s.localizer = {-356584.8125, 10.030140, 618472.4375};
    s.localizer_direction_deg = -54.415131;
    s.has_glideslope = true;
    s.glideslope = {-355396.8125, 10.044037, 616600.5};
    s.glide_angle_deg = 3.0;
    return s;
}

// Point on the localizer's extended centreline, `nm` beyond the glideslope
// antenna's along-track position, `offset_right_m` right of the inbound course,
// at `angle_deg` elevation as seen from the glideslope antenna.
// (DCS puts the GS antenna ~120 m beside the runway, so it is not on the LOC line.)
static Vec3 approach_point(const IlsStation& s, double nm, double offset_right_m, double angle_deg) {
    const double pi = 3.14159265358979323846;
    const double out = s.localizer_direction_deg * pi / 180.0;
    const double right = out + pi + pi / 2.0;
    const double gs_along = (s.glideslope.x - s.localizer.x) * std::cos(out) +
                            (s.glideslope.z - s.localizer.z) * std::sin(out);
    const double along = gs_along + nm * kMetresPerNm;
    Vec3 p;
    p.x = s.localizer.x + std::cos(out) * along + std::cos(right) * offset_right_m;
    p.z = s.localizer.z + std::sin(out) * along + std::sin(right) * offset_right_m;
    const double horiz = std::hypot(p.x - s.glideslope.x, p.z - s.glideslope.z);
    p.y = s.glideslope.y + std::tan(angle_deg * pi / 180.0) * horiz;
    return p;
}

int main() {
    const ReceiverConfig cfg;
    const IlsStation s = batumi();

    // Inbound course is the reciprocal of the beacons.lua direction (RWY 13 ~ 125.6 deg grid).
    {
        auto o = IlsReceiver::evaluate(s, approach_point(s, 5.0, 0.0, 3.0), cfg);
        CHECK_NEAR(o.inbound_course_deg, 125.584869, 1e-3);
    }

    // On centreline, on glide path: both needles centred and valid.
    {
        auto o = IlsReceiver::evaluate(s, approach_point(s, 5.0, 0.0, 3.0), cfg);
        CHECK(o.loc_valid);
        CHECK(o.gs_valid);
        CHECK_NEAR(o.loc_angle_deg, 0.0, 1e-6);
        CHECK_NEAR(o.gs_angle_deg, 0.0, 1e-6);
    }

    // Right of course gives a positive LOC deflection, left gives negative.
    {
        auto r = IlsReceiver::evaluate(s, approach_point(s, 5.0, 300.0, 3.0), cfg);
        auto l = IlsReceiver::evaluate(s, approach_point(s, 5.0, -300.0, 3.0), cfg);
        CHECK(r.loc_deflection > 0.2);
        CHECK(l.loc_deflection < -0.2);
        CHECK_NEAR(r.loc_angle_deg, -l.loc_angle_deg, 0.1);
    }

    // Far off course saturates at full scale.
    {
        auto o = IlsReceiver::evaluate(s, approach_point(s, 5.0, 3000.0, 3.0), cfg);
        CHECK(o.loc_valid);
        CHECK_NEAR(o.loc_deflection, 1.0, 1e-9);
    }

    // Above the path is positive, below is negative.
    {
        auto hi = IlsReceiver::evaluate(s, approach_point(s, 5.0, 0.0, 3.5), cfg);
        auto lo = IlsReceiver::evaluate(s, approach_point(s, 5.0, 0.0, 2.5), cfg);
        CHECK(hi.gs_valid && lo.gs_valid);
        CHECK_NEAR(hi.gs_angle_deg, 0.5, 1e-6);
        CHECK_NEAR(lo.gs_angle_deg, -0.5, 1e-6);
        CHECK(hi.gs_deflection > 0.0 && lo.gs_deflection < 0.0);
    }

    // Out of range: 25 nm out, both invalid.
    {
        auto o = IlsReceiver::evaluate(s, approach_point(s, 25.0, 0.0, 3.0), cfg);
        CHECK(!o.loc_valid);
        CHECK(!o.gs_valid);
    }

    // Behind the localizer (the far side of the runway): the back course, without a glideslope.
    {
        IlsStation behind = s;
        Vec3 p = approach_point(s, -4.0, 0.0, 3.0);  // negative distance = past the runway
        auto o = IlsReceiver::evaluate(behind, p, cfg);
        CHECK(o.loc_valid && o.back_course);
        CHECK(std::fabs(wrap_180(o.bearing_deg - o.inbound_course_deg - 180.0)) < 5.0); // back towards it
        CHECK(!o.gs_valid);
        CHECK_NEAR(o.loc_deflection, 0.0, 1e-6);
        // Front course sides: right of the inbound course still reads right.
        CHECK(IlsReceiver::evaluate(s, approach_point(s, -6.0, 200.0, 3.0), cfg).loc_deflection > 0.1);
        CHECK(!IlsReceiver::evaluate(s, approach_point(s, 5.0, 0.0, 3.0), cfg).back_course);
        CHECK(!IlsReceiver::evaluate(s, approach_point(s, -25.0, 0.0, 3.0), cfg).loc_valid);
    }

    // Both ends of a runway on one frequency (Vaziani): the one being approached wins, although
    // the other one's localizer is nearer.
    {
        IlsStation other = s;
        other.ident = "XXX";
        other.localizer = approach_point(s, 0.5, 0.0, 0.0);
        other.localizer_direction_deg = s.localizer_direction_deg + 180.0;
        for (const bool swap : {false, true}) {
            IlsReceiver rx;
            rx.add_station(swap ? other : s);
            rx.add_station(swap ? s : other);
            rx.tune(110300000.0);
            CHECK(rx.update(0.05, approach_point(s, 5.0, 0.0, 3.0)).ident == "ILU");
            CHECK(rx.update(0.05, approach_point(s, -6.0, 0.0, 3.0)).ident == "XXX");
        }
    }

    // DME: at the glideslope antenna unless the map has a paired one.
    {
        IlsStation d = s;
        const Vec3 p = approach_point(s, 5.0, 0.0, 3.0);
        CHECK_NEAR(IlsReceiver::evaluate(d, p, cfg).dme_nm, 5.0, 0.05);
        d.has_dme = true;
        d.dme = s.localizer;
        CHECK_NEAR(IlsReceiver::evaluate(d, p, cfg).dme_nm, IlsReceiver::evaluate(d, p, cfg).distance_nm, 1e-9);
    }

    // Markers: only overhead, and only while powered.
    {
        IlsReceiver rx;
        const Vec3 outer = approach_point(s, 3.0, 0.0, 0.0), middle = approach_point(s, 0.6, 0.0, 0.0);
        rx.add_marker({Marker::Outer, outer});
        rx.add_marker({Marker::Middle, middle});
        CHECK(rx.marker_at(approach_point(s, 3.0, 0.0, 3.0)) == Marker::Outer);
        CHECK(rx.marker_at(approach_point(s, 0.6, 0.0, 3.0)) == Marker::Middle);
        CHECK(rx.marker_at(approach_point(s, 1.5, 0.0, 3.0)) == Marker::None);
        CHECK(rx.marker_at({outer.x, outer.y + 3000.0, outer.z}) == Marker::None);
        rx.set_power(false);
        CHECK(rx.marker_at(approach_point(s, 3.0, 0.0, 3.0)) == Marker::None);
        rx.set_power(true);
        rx.clear_stations();
        CHECK(rx.marker_at(approach_point(s, 3.0, 0.0, 3.0)) == Marker::None);
    }

    // Wide sector: 20 deg off centreline at 8 nm is valid, at 15 nm it is not.
    {
        const double pi = 3.14159265358979323846;
        auto at = [&](double nm, double off_deg) {
            const double a = (s.localizer_direction_deg - off_deg) * pi / 180.0;  // - = right of inbound
            Vec3 p{s.localizer.x + std::cos(a) * nm * kMetresPerNm, 1000.0,
                   s.localizer.z + std::sin(a) * nm * kMetresPerNm};
            return IlsReceiver::evaluate(s, p, cfg);
        };
        CHECK(at(8.0, 20.0).loc_valid);
        CHECK(!at(15.0, 20.0).loc_valid);
        CHECK_NEAR(at(8.0, 20.0).ground_nm, 8.0, 1e-6);
        CHECK(at(8.0, 20.0).loc_angle_deg > 0.0);  // that side is right of the inbound course
    }

    // Receiver: tuning, damping and power.
    {
        IlsReceiver rx;
        rx.add_station(s);
        const Vec3 p = approach_point(s, 5.0, 600.0, 3.0);

        rx.tune(108900000.0);  // wrong frequency
        CHECK(!rx.update(0.05, p).tuned_station_found);

        rx.tune(110300000.0);
        const auto& first = rx.update(0.05, p);
        CHECK(first.tuned_station_found);
        CHECK(first.ident == "ILU");
        CHECK(first.loc_deflection > 0.0 && first.loc_deflection < 0.5);  // damped, still moving
        for (int i = 0; i < 100; ++i) rx.update(0.05, p);
        CHECK_NEAR(rx.output().loc_deflection,
                   IlsReceiver::evaluate(s, p, ReceiverConfig{}).loc_deflection, 1e-3);

        rx.set_power(false);
        CHECK(!rx.update(0.05, p).tuned_station_found);
        CHECK(!rx.output().loc_valid);
    }

    // Duplicate frequency: nearest station wins.
    {
        IlsReceiver rx;
        IlsStation far = s;
        far.ident = "FAR";
        far.localizer.x += 200000.0;
        far.glideslope.x += 200000.0;
        rx.add_station(far);
        rx.add_station(s);
        rx.tune(110300000.0);
        CHECK(rx.update(0.05, approach_point(s, 5.0, 0.0, 3.0)).ident == "ILU");
    }

    CHECK_NEAR(wrap_180(190.0), -170.0, 1e-9);
    CHECK_NEAR(wrap_360(-54.415131 + 180.0), 125.584869, 1e-6);

    if (g_failures == 0) std::printf("All ILS tests passed.\n");
    return g_failures == 0 ? 0 : 1;
}
