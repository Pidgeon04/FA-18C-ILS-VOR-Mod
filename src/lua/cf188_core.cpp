// Lua 5.1 C module loaded from cockpit Lua with:
//   local open = package.loadlib(path_to_dll, "luaopen_cf188_core")
//   local core = open()
//
// API (all functions live on the returned table):
//   core.version()                         -> string
//   core.clear_stations()
//   core.add_station(t)                    -> station count
//       t = { frequency_hz=, ident=, name=,
//             loc_x=, loc_y=, loc_z=, loc_direction_deg=,
//             gs_x=, gs_y=, gs_z=, glide_angle_deg=,
//             dme_x=, dme_y=, dme_z= }   (gs_* and dme_* optional)
//   core.add_marker(kind, x, y, z)         kind "OM"|"MM"
//   core.add_vor(t)                        -> VOR count
//       t = { frequency_hz=, ident=, name=, x=, y=, z=, dme=bool }
//   core.set_power(bool)                   one switch for both; the UFC page's mode decides
//                                          which receiver runs
//   core.mode()                            -> "VOR"|"ILS"
//   core.select_mode("VOR"|"ILS")          picked on the HSI; the UFC page follows
//   core.tune_vor(frequency_hz)
//   core.tune(frequency_hz)
//   core.tuned()                           -> frequency_hz
//   core.update(dt, x, y, z)               -> output table
//       { powered, found, loc_valid, gs_valid, loc, gs, loc_deg, gs_deg,
//         course_deg, dist_nm, dme_nm, bearing_deg, ground_nm, back_course, marker = "OM"|"MM"|"", ident, name }
//
//   core.update_vor(x, y, z)               -> output table (bearing is a grid bearing)
//       { found, valid, dme, bearing_deg, slant_nm, ground_nm, ident, name }
//
//   UFC VOR/ILS page:
//   core.ufc_press(button_name)            -> { forward = name|nil, request = "power"|"mode"|"tune"|"course"|"waypoint"|nil,
//                                            hz =, course =, waypoint = }
//       button names: AP IFF TCN ILS DL BCN ONOFF OPT1..OPT5 KEY0..KEY9 CLR ENT
//   core.ufc_tick(dt)
//   core.ufc_open_course()                 opens course entry (CSEL)
//   core.ufc_close()                       gives the UFC back to the stock avionics
//   core.ufc_course_open()                 -> bool
//   core.ufc_open_waypoint()               opens waypoint number entry (WYPT)
//   core.ufc_waypoint_open()               -> bool
//   core.ufc_display()                     -> { active, opt1..opt5, cue1..cue5, sp1, sp2, spnum }
//       (uses the selected receiver's power, frequency and ident)
//
// No C++ exception may cross into Lua: every entry point catches and
// converts to a Lua error.
#include <exception>
#include <memory>

extern "C" {
#include "lauxlib.h"
#include "lua.h"
}

#include "../core/ils_receiver.h"
#include "../core/ufc_ils_page.h"
#include "../core/vor_receiver.h"

#if defined(_WIN32)
#define CF188_EXPORT extern "C" __declspec(dllexport)
#else
#define CF188_EXPORT extern "C" __attribute__((visibility("default")))
#endif

namespace {

constexpr const char* kVersion = "CF188_Core 0.12.0";

// One receiver per DLL load. DCS creates a fresh cockpit Lua state per
// mission, and the Lua device calls clear_stations() on load.
cf188::IlsReceiver& receiver() {
    static cf188::IlsReceiver instance;
    return instance;
}

cf188::UfcIlsPage& ufc_page() {
    static cf188::UfcIlsPage instance;
    return instance;
}

cf188::VorReceiver& vor() {
    static cf188::VorReceiver instance;
    return instance;
}

bool g_power = false;

bool ils_selected() { return ufc_page().mode() == cf188::NavMode::Ils; }

double field_number(lua_State* L, int table, const char* key, bool required, double fallback = 0.0) {
    lua_getfield(L, table, key);
    double v = fallback;
    if (lua_isnumber(L, -1)) {
        v = lua_tonumber(L, -1);
    } else if (required) {
        lua_pop(L, 1);
        luaL_error(L, "add_station: missing number field '%s'", key);
    }
    lua_pop(L, 1);
    return v;
}

bool has_field(lua_State* L, int table, const char* key) {
    lua_getfield(L, table, key);
    const bool present = !lua_isnil(L, -1);
    lua_pop(L, 1);
    return present;
}

std::string field_string(lua_State* L, int table, const char* key) {
    lua_getfield(L, table, key);
    std::string s;
    if (lua_isstring(L, -1)) s = lua_tostring(L, -1);
    lua_pop(L, 1);
    return s;
}

template <typename F>
int guarded(lua_State* L, F&& body) {
    // luaL_error longjmps, so it must not be called from inside the catch
    // while C++ objects are alive. Record the message and raise afterwards.
    const char* failure = nullptr;
    int results = 0;
    try {
        results = body();
    } catch (const std::exception& e) {
        lua_pushstring(L, e.what());
        failure = "cf188_core: %s";
    } catch (...) {
        lua_pushstring(L, "unknown C++ exception");
        failure = "cf188_core: %s";
    }
    if (failure) return luaL_error(L, failure, lua_tostring(L, -1));
    return results;
}

int l_version(lua_State* L) {
    lua_pushstring(L, kVersion);
    return 1;
}

int l_clear_stations(lua_State* L) {
    return guarded(L, [&] {
        receiver().clear_stations();
        vor().clear_stations();
        return 0;
    });
}

int l_add_station(lua_State* L) {
    luaL_checktype(L, 1, LUA_TTABLE);
    cf188::IlsStation s;
    s.frequency_hz = field_number(L, 1, "frequency_hz", true);
    s.ident = field_string(L, 1, "ident");
    s.name = field_string(L, 1, "name");
    s.localizer.x = field_number(L, 1, "loc_x", true);
    s.localizer.y = field_number(L, 1, "loc_y", true);
    s.localizer.z = field_number(L, 1, "loc_z", true);
    s.localizer_direction_deg = field_number(L, 1, "loc_direction_deg", true);
    if (has_field(L, 1, "gs_x")) {
        s.has_glideslope = true;
        s.glideslope.x = field_number(L, 1, "gs_x", true);
        s.glideslope.y = field_number(L, 1, "gs_y", true);
        s.glideslope.z = field_number(L, 1, "gs_z", true);
        s.glide_angle_deg = field_number(L, 1, "glide_angle_deg", false, 3.0);
    }
    if (has_field(L, 1, "dme_x")) {
        s.has_dme = true;
        s.dme.x = field_number(L, 1, "dme_x", true);
        s.dme.y = field_number(L, 1, "dme_y", true);
        s.dme.z = field_number(L, 1, "dme_z", true);
    }
    return guarded(L, [&] {
        receiver().add_station(s);
        lua_pushnumber(L, static_cast<lua_Number>(receiver().station_count()));
        return 1;
    });
}

int l_add_marker(lua_State* L) {
    const char* kind = luaL_checkstring(L, 1);
    const cf188::Vec3 at{luaL_checknumber(L, 2), luaL_checknumber(L, 3), luaL_checknumber(L, 4)};
    return guarded(L, [&] {
        receiver().add_marker({kind[0] == 'O' ? cf188::Marker::Outer : cf188::Marker::Middle, at});
        return 0;
    });
}

int l_set_power(lua_State* L) {
    const bool on = lua_toboolean(L, 1) != 0;
    return guarded(L, [&] {
        g_power = on;
        return 0;
    });
}

int l_tune(lua_State* L) {
    const double hz = luaL_checknumber(L, 1);
    return guarded(L, [&] {
        receiver().tune(hz);
        return 0;
    });
}

int l_add_vor(lua_State* L) {
    luaL_checktype(L, 1, LUA_TTABLE);
    cf188::VorStation s;
    s.frequency_hz = field_number(L, 1, "frequency_hz", true);
    s.ident = field_string(L, 1, "ident");
    s.name = field_string(L, 1, "name");
    s.position.x = field_number(L, 1, "x", true);
    s.position.y = field_number(L, 1, "y", true);
    s.position.z = field_number(L, 1, "z", true);
    lua_getfield(L, 1, "dme");
    s.has_dme = lua_toboolean(L, -1) != 0;
    lua_pop(L, 1);
    return guarded(L, [&] {
        vor().add_station(s);
        lua_pushnumber(L, static_cast<lua_Number>(vor().station_count()));
        return 1;
    });
}

int l_tune_vor(lua_State* L) {
    vor().tune(luaL_checknumber(L, 1));
    return 0;
}

int l_mode(lua_State* L) {
    lua_pushstring(L, ils_selected() ? "ILS" : "VOR");
    return 1;
}

int l_tuned(lua_State* L) {
    lua_pushnumber(L, receiver().tuned_frequency_hz());
    return 1;
}

void set_bool(lua_State* L, const char* k, bool v) {
    lua_pushboolean(L, v ? 1 : 0);
    lua_setfield(L, -2, k);
}
void set_num(lua_State* L, const char* k, double v) {
    lua_pushnumber(L, v);
    lua_setfield(L, -2, k);
}
void set_str(lua_State* L, const char* k, const std::string& v) {
    lua_pushlstring(L, v.data(), v.size());
    lua_setfield(L, -2, k);
}

int l_update(lua_State* L) {
    const double dt = luaL_checknumber(L, 1);
    const cf188::Vec3 ac{luaL_checknumber(L, 2), luaL_checknumber(L, 3), luaL_checknumber(L, 4)};
    cf188::ReceiverOutput o;
    cf188::Marker marker = cf188::Marker::None;
    const int rc = guarded(L, [&] {
        receiver().set_power(g_power && ils_selected());
        o = receiver().update(dt, ac);
        marker = receiver().marker_at(ac);
        return 0;
    });
    (void)rc;
    lua_createtable(L, 0, 19);
    set_num(L, "bearing_deg", o.bearing_deg);
    set_num(L, "ground_nm", o.ground_nm);
    set_num(L, "gs_nm", o.gs_nm);
    set_num(L, "glide_deg", o.glide_angle_deg);
    set_num(L, "dme_nm", o.dme_nm);
    set_bool(L, "back_course", o.back_course);
    set_str(L, "marker", marker == cf188::Marker::Outer ? "OM" : marker == cf188::Marker::Middle ? "MM" : "");
    set_bool(L, "powered", o.powered);
    set_bool(L, "found", o.tuned_station_found);
    set_bool(L, "loc_valid", o.loc_valid);
    set_bool(L, "gs_valid", o.gs_valid);
    set_num(L, "loc", o.loc_deflection);
    set_num(L, "gs", o.gs_deflection);
    set_num(L, "loc_deg", o.loc_angle_deg);
    set_num(L, "gs_deg", o.gs_angle_deg);
    set_num(L, "course_deg", o.inbound_course_deg);
    set_num(L, "dist_nm", o.distance_nm);
    set_str(L, "ident", o.ident);
    set_str(L, "name", o.name);
    return 1;
}

int l_update_vor(lua_State* L) {
    const cf188::Vec3 ac{luaL_checknumber(L, 1), luaL_checknumber(L, 2), luaL_checknumber(L, 3)};
    cf188::VorOutput o;
    guarded(L, [&] {
        o = vor().update(g_power && !ils_selected(), ac);
        return 0;
    });
    lua_createtable(L, 0, 8);
    set_bool(L, "found", o.found);
    set_bool(L, "valid", o.valid);
    set_bool(L, "dme", o.has_dme);
    set_num(L, "bearing_deg", o.bearing_deg);
    set_num(L, "slant_nm", o.slant_nm);
    set_num(L, "ground_nm", o.ground_nm);
    set_str(L, "ident", o.ident);
    set_str(L, "name", o.name);
    return 1;
}

int l_ufc_press(lua_State* L) {
    const char* name = luaL_checkstring(L, 1);
    cf188::UfcButton button;
    if (!cf188::ufc_button_from_name(name, button)) return luaL_error(L, "ufc_press: unknown button '%s'", name);
    cf188::UfcPressResult r;
    guarded(L, [&] {
        r = ufc_page().press(button);
        return 0;
    });
    lua_createtable(L, 0, 4);
    if (r.forward) set_str(L, "forward", cf188::ufc_button_name(r.forward_button));
    const char* req = nullptr;
    switch (r.request) {
        case cf188::UfcRequest::TogglePower: req = "power"; break;
        case cf188::UfcRequest::SelectMode: req = "mode"; break;
        case cf188::UfcRequest::Tune: req = "tune"; break;
        case cf188::UfcRequest::SetCourse: req = "course"; break;
        case cf188::UfcRequest::GoToWaypoint: req = "waypoint"; break;
        case cf188::UfcRequest::None: break;
    }
    if (req) set_str(L, "request", req);
    set_num(L, "hz", r.tune_hz);
    set_num(L, "course", r.course_deg);
    set_num(L, "waypoint", r.waypoint);
    return 1;
}

int l_ufc_tick(lua_State* L) {
    const double dt = luaL_checknumber(L, 1);
    ufc_page().tick(dt);
    return 0;
}

int l_ufc_open_course(lua_State* L) {
    return guarded(L, [&] {
        ufc_page().open_course();
        return 0;
    });
}

int l_ufc_close(lua_State*) {
    ufc_page().close();
    return 0;
}

int l_ufc_course_open(lua_State* L) {
    lua_pushboolean(L, ufc_page().course_open());
    return 1;
}

int l_ufc_open_waypoint(lua_State* L) {
    return guarded(L, [&] {
        ufc_page().open_waypoint();
        return 0;
    });
}

int l_ufc_waypoint_open(lua_State* L) {
    lua_pushboolean(L, ufc_page().waypoint_open());
    return 1;
}

int l_select_mode(lua_State* L) {
    const std::string mode = luaL_checkstring(L, 1);
    if (mode != "VOR" && mode != "ILS") return luaL_error(L, "select_mode: unknown mode '%s'", lua_tostring(L, 1));
    ufc_page().select_mode(mode == "VOR" ? cf188::NavMode::Vor : cf188::NavMode::Ils);
    return 0;
}

// Whether the pilot chose command steering when installing.
int l_set_steering_installed(lua_State* L) {
    ufc_page().set_steering_installed(lua_toboolean(L, 1) != 0);
    return 0;
}

// The ILS course typed on the UFC (nil until then), and whether command steering is on.
int l_ils_steering(lua_State* L) {
    const int course = ufc_page().ils_course();
    if (course >= 0) {
        lua_pushinteger(L, course);
    } else {
        lua_pushnil(L);
    }
    lua_pushboolean(L, ufc_page().steering_on());
    return 2;
}

int l_ufc_display(lua_State* L) {
    const bool ils = ils_selected();
    cf188::UfcReceiverStatus s;
    s.powered = g_power;
    s.station_found = ils ? receiver().output().tuned_station_found : vor().output().found;
    s.tuned_hz = ils ? receiver().tuned_frequency_hz() : vor().tuned_frequency_hz();
    s.ident = ils ? receiver().output().ident : vor().output().ident;
    cf188::UfcDisplay d;
    guarded(L, [&] {
        d = ufc_page().display(s);
        return 0;
    });
    lua_createtable(L, 0, 14);
    set_bool(L, "active", d.active);
    set_bool(L, "entering", d.entering);
    static const char* kOpt[] = {"opt1", "opt2", "opt3", "opt4", "opt5"};
    static const char* kCue[] = {"cue1", "cue2", "cue3", "cue4", "cue5"};
    for (int i = 0; i < 5; ++i) {
        set_str(L, kOpt[i], d.option[i]);
        set_str(L, kCue[i], d.cue[i] ? ":" : "");
    }
    set_str(L, "sp1", d.scratch_left1);
    set_str(L, "sp2", d.scratch_left2);
    set_str(L, "spnum", d.scratch_number);
    return 1;
}

const luaL_Reg kFunctions[] = {
    {"version", l_version},
    {"clear_stations", l_clear_stations},
    {"add_station", l_add_station},
    {"add_vor", l_add_vor},
    {"add_marker", l_add_marker},
    {"set_power", l_set_power},
    {"mode", l_mode},
    {"select_mode", l_select_mode},
    {"tune_vor", l_tune_vor},
    {"update_vor", l_update_vor},
    {"tune", l_tune},
    {"tuned", l_tuned},
    {"update", l_update},
    {"ils_steering", l_ils_steering},
    {"set_steering_installed", l_set_steering_installed},
    {"ufc_press", l_ufc_press},
    {"ufc_tick", l_ufc_tick},
    {"ufc_open_course", l_ufc_open_course},
    {"ufc_close", l_ufc_close},
    {"ufc_course_open", l_ufc_course_open},
    {"ufc_open_waypoint", l_ufc_open_waypoint},
    {"ufc_waypoint_open", l_ufc_waypoint_open},
    {"ufc_display", l_ufc_display},
    {nullptr, nullptr},
};

}  // namespace

CF188_EXPORT int luaopen_cf188_core(lua_State* L) {
    // Return a fresh table instead of registering a global, so the cockpit
    // script decides where the module lives.
    lua_newtable(L);
    luaL_register(L, nullptr, kFunctions);
    return 1;
}
