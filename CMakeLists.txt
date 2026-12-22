cmake_minimum_required(VERSION 3.20)
project(CF188_Core LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

option(CF188_BUILD_TESTS "Build the core unit tests" ON)

# --- Pure C++ core (no Lua, no DCS) ------------------------------------------
add_library(cf188_core_lib STATIC src/core/ils_receiver.cpp src/core/ufc_ils_page.cpp src/core/vor_receiver.cpp)
target_include_directories(cf188_core_lib PUBLIC src/core)
set_target_properties(cf188_core_lib PROPERTIES POSITION_INDEPENDENT_CODE ON)

# --- Lua 5.1 module: CF188_Core.dll -------------------------------------------
# On Windows we link against DCS's own bin/lua.dll through an import library
# generated from third_party/lua51/lua.def. Never ship or link a second Lua.
set(LUA51_INCLUDE ${CMAKE_SOURCE_DIR}/third_party/lua51/include)

if(MSVC)
  # Static CRT: the DLL then needs nothing beyond what DCS already loads.
  set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
  set_property(TARGET cf188_core_lib PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

  set(LUA_DEF ${CMAKE_SOURCE_DIR}/third_party/lua51/lua.def)
  set(LUA_IMPLIB ${CMAKE_BINARY_DIR}/lua.lib)
  add_custom_command(
    OUTPUT ${LUA_IMPLIB}
    COMMAND ${CMAKE_AR} /nologo /def:${LUA_DEF} /machine:x64 /out:${LUA_IMPLIB}
    DEPENDS ${LUA_DEF}
    COMMENT "Generating lua.lib import library for DCS bin/lua.dll")
  add_custom_target(lua_implib DEPENDS ${LUA_IMPLIB})

  add_library(CF188_Core SHARED src/lua/cf188_core.cpp)
  add_dependencies(CF188_Core lua_implib)
  target_include_directories(CF188_Core PRIVATE ${LUA51_INCLUDE})
  target_link_libraries(CF188_Core PRIVATE cf188_core_lib ${LUA_IMPLIB})
  target_compile_options(CF188_Core PRIVATE /W4 /EHsc)
  # Keep PDBs in Release so a crash in DCS can be debugged.
  target_compile_options(CF188_Core PRIVATE $<$<CONFIG:Release>:/Zi>)
  target_link_options(CF188_Core PRIVATE $<$<CONFIG:Release>:/DEBUG /OPT:REF /OPT:ICF>)
else()
  # Linux/macOS: build the module against the system Lua 5.1 so the binding
  # can be smoke-tested with the lua5.1 interpreter. Not used by DCS.
  find_path(SYS_LUA51_INCLUDE lua.h PATH_SUFFIXES lua5.1)
  find_library(SYS_LUA51_LIB NAMES lua5.1 lua51)
  if(SYS_LUA51_INCLUDE AND SYS_LUA51_LIB)
    add_library(CF188_Core MODULE src/lua/cf188_core.cpp)
    set_target_properties(CF188_Core PROPERTIES PREFIX "")
    target_include_directories(CF188_Core PRIVATE ${SYS_LUA51_INCLUDE})
    target_link_libraries(CF188_Core PRIVATE cf188_core_lib ${SYS_LUA51_LIB})
    target_compile_options(CF188_Core PRIVATE -Wall -Wextra -fvisibility=hidden)
  else()
    message(STATUS "System Lua 5.1 not found: skipping the Lua module on this platform")
  endif()
endif()

# --- Tests ----------------------------------------------------------------------
if(CF188_BUILD_TESTS)
  enable_testing()
  add_executable(test_ils tests/test_ils.cpp)
  target_link_libraries(test_ils PRIVATE cf188_core_lib)
  if(MSVC)
    set_property(TARGET test_ils PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
  endif()
  add_test(NAME ils_core COMMAND test_ils)

  add_executable(test_ufc tests/test_ufc.cpp)
  target_link_libraries(test_ufc PRIVATE cf188_core_lib)
  if(MSVC)
    set_property(TARGET test_ufc PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
  endif()
  add_test(NAME ufc_page COMMAND test_ufc)

  add_executable(test_vor tests/test_vor.cpp)
  target_link_libraries(test_vor PRIVATE cf188_core_lib)
  if(MSVC)
    set_property(TARGET test_vor PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
  endif()
  add_test(NAME vor_core COMMAND test_vor)

  find_program(LUA51_EXE NAMES lua5.1 lua51)
  if(LUA51_EXE AND TARGET CF188_Core AND NOT MSVC)
    add_test(NAME lua_binding
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_binding.lua $<TARGET_FILE:CF188_Core>)
    add_test(NAME cockpit_device
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_device.lua $<TARGET_FILE:CF188_Core>
                     ${CMAKE_SOURCE_DIR}/mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188)
    add_test(NAME cockpit_device_no_steering
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_device.lua $<TARGET_FILE:CF188_Core>
                     ${CMAKE_SOURCE_DIR}/mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188 no-steering)
  endif()
  if(LUA51_EXE)
    add_test(NAME hsi_stock_page
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_hsi_page.lua
                     ${CMAKE_SOURCE_DIR}/mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188)
    add_test(NAME main_panel
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_main_panel.lua
                     ${CMAKE_SOURCE_DIR}/mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188)
    add_test(NAME ufc_stock_page
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_ufc_page.lua
                     ${CMAKE_SOURCE_DIR}/mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188)
    add_test(NAME capabilities
             COMMAND ${LUA51_EXE} ${CMAKE_SOURCE_DIR}/tests/test_capabilities.lua ${CMAKE_SOURCE_DIR})
  endif()
endif()
