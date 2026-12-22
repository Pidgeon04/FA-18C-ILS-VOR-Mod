// CF-188 land ILS receiver model.
//
// Pure C++ (no Lua, no DCS headers) so it can be unit tested on any machine.
//
// Coordinate frame: DCS world coordinates in metres.
//   x = north, y = up (altitude above sea level), z = east.
// Angles in degrees. Headings are measured clockwise from grid north (+x).
//
// Sign conventions for the outputs:
//   loc_deflection > 0  -> aircraft is RIGHT of the inbound course
//                          (the course is to the pilot's left, fly left).
//   gs_deflection  > 0  -> aircraft is ABOVE the glide path (fly down).
// Both are normalised: +/-1.0 is full-scale deflection and values are clamped.
#pragma once

#include <string>
#include <vector>

namespace cf188 {

struct Vec3 {
    double x = 0.0;  // north
    double y = 0.0;  // up
    double z = 0.0;  // east
};

// One ILS installation: a localizer plus an optional glideslope on the same frequency.
struct IlsStation {
    std::string ident;           // Morse ident, e.g. "ILU"
    std::string name;            // Airfield display name, e.g. "Batumi"
    double frequency_hz = 0.0;   // e.g. 110300000
    Vec3 localizer;              // localizer antenna position
    // Direction value from the map's beacons.lua. In DCS this points from the
    // localizer OUT along the approach, i.e. the reciprocal of the inbound course.
    double localizer_direction_deg = 0.0;
    bool has_glideslope = false;
    Vec3 glideslope;             // glideslope antenna position
    double glide_angle_deg = 3.0;
    bool has_dme = false;        // a DME paired with this ILS on the map
    Vec3 dme;
};

// 75 MHz marker beacon on the approach: outer or middle.
enum class Marker { None, Outer, Middle };
struct MarkerBeacon {
    Marker kind = Marker::None;
    Vec3 position;
};

struct ReceiverConfig {
    double loc_full_scale_deg = 2.5;    // angular offset that gives full-scale LOC deflection
    double gs_full_scale_deg = 0.7;     // angular offset that gives full-scale GS deflection
    double loc_range_narrow_nm = 18.0;  // coverage inside +/-loc_narrow_sector_deg
    double loc_narrow_sector_deg = 10.0;
    double loc_range_wide_nm = 10.0;    // coverage inside +/-loc_wide_sector_deg
    double loc_wide_sector_deg = 35.0;
    double gs_range_nm = 10.0;
    double gs_sector_deg = 8.0;         // GS only valid this close to the centreline
    double gs_max_elevation_factor = 1.75;  // GS valid from 0.45x to 1.75x the glide angle (ICAO)
    double gs_min_elevation_factor = 0.45;
    double frequency_tolerance_hz = 1000.0;
    double needle_time_constant_s = 0.3;  // first-order damping on both needles
};

struct ReceiverOutput {
    bool powered = false;
    bool tuned_station_found = false;
    bool loc_valid = false;
    bool back_course = false;        // on the far side of the localizer: LOC only
    bool gs_valid = false;
    double loc_deflection = 0.0;     // normalised, see header comment
    double gs_deflection = 0.0;      // normalised, see header comment
    double loc_angle_deg = 0.0;      // raw angular offset from the centreline (+ = right), measured
                                     // from the far side's centreline on the back course
    double gs_angle_deg = 0.0;       // raw angular offset from the glide path (+ = above)
    double inbound_course_deg = 0.0; // grid heading of the inbound course, 0..360
    double distance_nm = 0.0;        // slant range to the localizer antenna
    double bearing_deg = 0.0;        // grid bearing from the aircraft to the localizer antenna, 0..360
    double ground_nm = 0.0;          // horizontal range to it
    double gs_nm = 0.0;              // slant range to the glideslope antenna, 0 without one
    double glide_angle_deg = 3.0;
    double dme_nm = 0.0;             // slant range to the DME; without one on the map, to the
                                     // glideslope antenna (touchdown), where ILS DMEs usually are
    std::string ident;
    std::string name;
};

class IlsReceiver {
public:
    explicit IlsReceiver(ReceiverConfig config = {});

    void clear_stations();
    void add_station(const IlsStation& station);
    std::size_t station_count() const { return stations_.size(); }

    void set_power(bool on) { powered_ = on; }
    void tune(double frequency_hz);
    double tuned_frequency_hz() const { return tuned_hz_; }

    // Advance the model by dt seconds with the aircraft at `aircraft`.
    const ReceiverOutput& update(double dt, const Vec3& aircraft);
    const ReceiverOutput& output() const { return out_; }

    void add_marker(const MarkerBeacon& marker) { markers_.push_back(marker); }
    // The marker being passed over, if any. Every marker is on 75 MHz, whatever is tuned.
    Marker marker_at(const Vec3& aircraft) const;

    // Undamped geometry for one station (used by update and by tests).
    static ReceiverOutput evaluate(const IlsStation& station, const Vec3& aircraft,
                                   const ReceiverConfig& config);

private:
    const IlsStation* find_station(const Vec3& aircraft) const;

    ReceiverConfig config_;
    std::vector<IlsStation> stations_;
    std::vector<MarkerBeacon> markers_;
    bool powered_ = true;
    double tuned_hz_ = 0.0;
    ReceiverOutput out_;
    double loc_filtered_ = 0.0;
    double gs_filtered_ = 0.0;
};

// Helpers exposed for tests.
double wrap_180(double deg);
double wrap_360(double deg);
constexpr double kMetresPerNm = 1852.0;

}  // namespace cf188
