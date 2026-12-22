// CF-188 VOR receiver model: bearing and distance to the tuned station.
//
// Same frame and units as ils_receiver.h. Bearings here are GRID bearings (clockwise from
// +x); the cockpit script adds the magnetic variation, which only DCS knows.
#pragma once

#include <string>
#include <vector>

#include "ils_receiver.h"

namespace cf188 {

struct VorStation {
    std::string ident;
    std::string name;
    double frequency_hz = 0.0;
    Vec3 position;
    bool has_dme = false;  // VOR/DME and VORTAC stations also give distance
};

struct VorOutput {
    bool found = false;        // a station on the map uses this frequency
    bool valid = false;        // powered and close enough to receive
    bool has_dme = false;
    double bearing_deg = 0.0;  // grid bearing aircraft -> station, 0..360
    double slant_nm = 0.0;     // what DME shows
    double ground_nm = 0.0;    // horizontal distance, for the map picture
    std::string ident;
    std::string name;
};

class VorReceiver {
public:
    void clear_stations() { stations_.clear(); }
    void add_station(const VorStation& station) { stations_.push_back(station); }
    std::size_t station_count() const { return stations_.size(); }

    void tune(double frequency_hz) { tuned_hz_ = frequency_hz; }
    double tuned_frequency_hz() const { return tuned_hz_; }

    const VorOutput& update(bool powered, const Vec3& aircraft);
    const VorOutput& output() const { return out_; }

    // Radio horizon for an aircraft at the given height above the station.
    static double reception_range_nm(double height_above_station_m);

private:
    std::vector<VorStation> stations_;
    double tuned_hz_ = 0.0;
    VorOutput out_;
};

}  // namespace cf188
