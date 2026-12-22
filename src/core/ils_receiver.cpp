#include "ils_receiver.h"

#include <algorithm>
#include <cmath>
#include <limits>

namespace cf188 {
namespace {

constexpr double kPi = 3.14159265358979323846;
inline double deg2rad(double d) { return d * kPi / 180.0; }
inline double rad2deg(double r) { return r * 180.0 / kPi; }
inline double clamp1(double v) { return std::max(-1.0, std::min(1.0, v)); }

double horizontal_distance(const Vec3& a, const Vec3& b) {
    return std::hypot(a.x - b.x, a.z - b.z);
}

double slant_distance(const Vec3& a, const Vec3& b) {
    const double dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z;
    return std::sqrt(dx * dx + dy * dy + dz * dz);
}

}  // namespace

double wrap_180(double deg) {
    double r = std::fmod(deg + 180.0, 360.0);
    if (r < 0) r += 360.0;
    return r - 180.0;
}

double wrap_360(double deg) {
    double r = std::fmod(deg, 360.0);
    if (r < 0) r += 360.0;
    return r;
}

IlsReceiver::IlsReceiver(ReceiverConfig config) : config_(config) {}

void IlsReceiver::clear_stations() {
    stations_.clear();
    markers_.clear();
}

void IlsReceiver::add_station(const IlsStation& station) { stations_.push_back(station); }

void IlsReceiver::tune(double frequency_hz) {
    if (std::fabs(frequency_hz - tuned_hz_) > config_.frequency_tolerance_hz) {
        // New frequency: needles start from centre, like a real receiver re-acquiring.
        loc_filtered_ = 0.0;
        gs_filtered_ = 0.0;
    }
    tuned_hz_ = frequency_hz;
}

const IlsStation* IlsReceiver::find_station(const Vec3& aircraft) const {
    // Several runways can share a frequency on one map, even the two ends of one runway
    // (Vaziani). Only one of those would be switched on, so prefer the one we are on the front
    // course of, then one with any signal, then the nearest.
    const IlsStation* best = nullptr;
    double best_dist = std::numeric_limits<double>::max();
    int best_rank = -1;
    for (const auto& s : stations_) {
        if (std::fabs(s.frequency_hz - tuned_hz_) > config_.frequency_tolerance_hz) continue;
        const double d = horizontal_distance(aircraft, s.localizer);
        const ReceiverOutput o = evaluate(s, aircraft, config_);
        const int rank = !o.loc_valid ? 0 : o.back_course ? 1 : 2;
        if (rank > best_rank || (rank == best_rank && d < best_dist)) {
            best_rank = rank;
            best_dist = d;
            best = &s;
        }
    }
    return best;
}

ReceiverOutput IlsReceiver::evaluate(const IlsStation& s, const Vec3& ac,
                                     const ReceiverConfig& cfg) {
    ReceiverOutput o;
    o.powered = true;
    o.tuned_station_found = true;
    o.ident = s.ident;
    o.name = s.name;

    const double inbound = wrap_360(s.localizer_direction_deg + 180.0);
    o.inbound_course_deg = inbound;
    o.distance_nm = slant_distance(ac, s.localizer) / kMetresPerNm;

    const Vec3& dme = s.has_dme ? s.dme : s.has_glideslope ? s.glideslope : s.localizer;
    o.dme_nm = slant_distance(ac, dme) / kMetresPerNm;

    // --- Localizer ------------------------------------------------------------
    // Unit vectors in the horizontal (north, east) plane.
    const double out_n = std::cos(deg2rad(s.localizer_direction_deg));
    const double out_e = std::sin(deg2rad(s.localizer_direction_deg));
    // Right of the INBOUND heading = inbound + 90 deg = outbound - 90 deg.
    const double right_n = std::cos(deg2rad(inbound + 90.0));
    const double right_e = std::sin(deg2rad(inbound + 90.0));

    const double rn = ac.x - s.localizer.x;
    const double re = ac.z - s.localizer.z;
    const double along_out = rn * out_n + re * out_e;  // > 0: aircraft is on the approach side
    const double cross_right = rn * right_n + re * right_e;

    // The antenna radiates the same pattern backwards. Which side is "right" stays that of the
    // front course, so flying the back course inbound the needle reads the wrong way round, as
    // it does on a receiver without a back course setting. ILS/ils_device.lua corrects that.
    o.back_course = along_out < 0.0;
    const double loc_angle = rad2deg(std::atan2(cross_right, std::fabs(along_out)));  // -90..90
    o.loc_angle_deg = loc_angle;

    const double horiz_nm = std::hypot(rn, re) / kMetresPerNm;
    o.ground_nm = horiz_nm;
    o.bearing_deg = wrap_360(rad2deg(std::atan2(-re, -rn)));
    const double abs_loc = std::fabs(loc_angle);
    o.loc_valid = (abs_loc <= cfg.loc_narrow_sector_deg && horiz_nm <= cfg.loc_range_narrow_nm) ||
                  (abs_loc <= cfg.loc_wide_sector_deg && horiz_nm <= cfg.loc_range_wide_nm);
    o.loc_deflection = o.loc_valid ? clamp1(loc_angle / cfg.loc_full_scale_deg) : 0.0;

    // --- Glideslope -------------------------------------------------------------
    if (s.has_glideslope) {
        const double gs_horiz = horizontal_distance(ac, s.glideslope);
        const double height = ac.y - s.glideslope.y;
        const double elevation = rad2deg(std::atan2(height, std::max(gs_horiz, 1.0)));
        o.gs_nm = slant_distance(ac, s.glideslope) / kMetresPerNm;
        o.glide_angle_deg = s.glide_angle_deg;
        o.gs_angle_deg = elevation - s.glide_angle_deg;

        const bool in_sector = along_out > 0.0 && abs_loc <= cfg.gs_sector_deg;
        const bool in_range = gs_horiz / kMetresPerNm <= cfg.gs_range_nm;
        const bool in_elev = elevation >= cfg.gs_min_elevation_factor * s.glide_angle_deg &&
                             elevation <= cfg.gs_max_elevation_factor * s.glide_angle_deg;
        o.gs_valid = in_sector && in_range && in_elev;
        o.gs_deflection = o.gs_valid ? clamp1(o.gs_angle_deg / cfg.gs_full_scale_deg) : 0.0;
    }
    return o;
}

Marker IlsReceiver::marker_at(const Vec3& ac) const {
    if (!powered_) return Marker::None;
    // Upright fan of signal, sized to the usual cue times on a 3 degree approach: about 600 m
    // across at an outer marker (300 m high) and 300 m at a middle marker (60 m high).
    constexpr double kMaxHeight = 1500.0;
    for (const auto& m : markers_) {
        const double height = ac.y - m.position.y;
        if (height < 0.0 || height > kMaxHeight) continue;
        const double at_least = m.kind == Marker::Outer ? 300.0 : 150.0;
        if (horizontal_distance(ac, m.position) <= std::max(at_least, height)) return m.kind;
    }
    return Marker::None;
}

const ReceiverOutput& IlsReceiver::update(double dt, const Vec3& aircraft) {
    const IlsStation* station = powered_ ? find_station(aircraft) : nullptr;

    ReceiverOutput next;
    if (station) {
        next = evaluate(*station, aircraft, config_);
    } else {
        next.powered = powered_;
    }

    // First-order damping so the needles glide instead of jumping.
    const double tau = config_.needle_time_constant_s;
    const double k = (tau > 0.0 && dt > 0.0) ? std::min(1.0, dt / tau) : 1.0;
    const double loc_target = next.loc_valid ? next.loc_deflection : 0.0;
    const double gs_target = next.gs_valid ? next.gs_deflection : 0.0;
    loc_filtered_ += (loc_target - loc_filtered_) * k;
    gs_filtered_ += (gs_target - gs_filtered_) * k;
    next.loc_deflection = loc_filtered_;
    next.gs_deflection = gs_filtered_;

    out_ = next;
    return out_;
}

}  // namespace cf188
