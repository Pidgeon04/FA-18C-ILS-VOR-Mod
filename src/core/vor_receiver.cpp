#include "vor_receiver.h"

#include <algorithm>
#include <cmath>

namespace cf188 {
namespace {
constexpr double kRadToDeg = 180.0 / 3.14159265358979323846;
constexpr double kFeetPerMetre = 3.280839895;
constexpr double kFrequencyToleranceHz = 1000.0;
constexpr double kMaxRangeNm = 200.0;
constexpr double kAntennaHeightFt = 50.0;  // stands in for the station's mast
}  // namespace

double VorReceiver::reception_range_nm(double height_m) {
    const double height_ft = std::max(0.0, height_m * kFeetPerMetre);
    return std::min(kMaxRangeNm, 1.23 * (std::sqrt(height_ft) + std::sqrt(kAntennaHeightFt)));
}

const VorOutput& VorReceiver::update(bool powered, const Vec3& ac) {
    out_ = VorOutput{};
    if (!powered) return out_;

    // Frequencies are reused across a map: take the nearest station.
    const VorStation* best = nullptr;
    double best_m = 0.0;
    for (const auto& s : stations_) {
        if (std::fabs(s.frequency_hz - tuned_hz_) > kFrequencyToleranceHz) continue;
        const double d = std::hypot(s.position.x - ac.x, s.position.z - ac.z);
        if (!best || d < best_m) {
            best = &s;
            best_m = d;
        }
    }
    if (!best) return out_;

    const double up = ac.y - best->position.y;
    out_.found = true;
    out_.has_dme = best->has_dme;
    out_.ident = best->ident;
    out_.name = best->name;
    out_.bearing_deg =
        wrap_360(std::atan2(best->position.z - ac.z, best->position.x - ac.x) * kRadToDeg);
    out_.ground_nm = best_m / kMetresPerNm;
    out_.slant_nm = std::hypot(best_m, up) / kMetresPerNm;
    out_.valid = out_.ground_nm <= reception_range_nm(up);
    return out_;
}

}  // namespace cf188
