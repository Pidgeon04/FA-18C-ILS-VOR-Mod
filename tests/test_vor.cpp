// Unit tests for the VOR receiver.
#include <cmath>
#include <cstdio>

#include "../src/core/vor_receiver.h"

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

int main() {
    const double nm = kMetresPerNm;
    VorReceiver r;
    r.add_station({"AAA", "Near", 116900000.0, {0, 600, 0}, true});
    r.add_station({"BBB", "Far, same frequency", 116900000.0, {0, 600, 300 * nm}, true});
    r.add_station({"CCC", "No DME", 112300000.0, {0, 600, 0}, false});
    r.tune(116900000.0);

    // 30 nm south of the station: it bears north. 40 nm east: it bears west.
    auto o = r.update(true, {-30 * nm, 3600, 0});
    CHECK(o.found && o.valid && o.has_dme && o.ident == "AAA");
    CHECK_NEAR(o.bearing_deg, 0.0, 1e-6);
    CHECK_NEAR(o.ground_nm, 30.0, 1e-6);
    CHECK(o.slant_nm > o.ground_nm);
    o = r.update(true, {0, 3600, 40 * nm});
    CHECK_NEAR(o.bearing_deg, 270.0, 1e-6);

    // Overhead, DME shows height.
    o = r.update(true, {0, 600 + nm, 0});
    CHECK_NEAR(o.slant_nm, 1.0, 1e-6);

    // Below the radio horizon.
    CHECK(!r.update(true, {-60 * nm, 650, 0}).valid);
    CHECK(r.update(true, {-60 * nm, 5000, 0}).valid);

    r.tune(112300000.0);
    o = r.update(true, {-5 * nm, 1500, 0});
    CHECK(o.valid && !o.has_dme && o.ident == "CCC");

    CHECK(!r.update(false, {-5 * nm, 1500, 0}).found);
    r.tune(108000000.0);
    CHECK(!r.update(true, {-5 * nm, 1500, 0}).found);

    if (g_failures == 0) std::printf("All VOR tests passed.\n");
    return g_failures == 0 ? 0 : 1;
}
