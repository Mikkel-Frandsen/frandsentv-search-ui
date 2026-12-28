# Lights and air purifier for FrandsenTV. See README.md for how to add it to the app.
cmake_minimum_required(VERSION 3.24)
project(FrandsenTVRoom LANGUAGES CXX)

if(NOT CMAKE_CXX_STANDARD)
    set(CMAKE_CXX_STANDARD 20)
endif()
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

set(CMAKE_FIND_PACKAGE_TARGETS_GLOBAL TRUE)     # so the app that links this finds them too
find_package(Qt6 6.7 REQUIRED COMPONENTS Core DBus Network WebSockets)

add_library(frandsentv-room STATIC
    HueLight.h HueLight.cpp
    HueFinder.h HueFinder.cpp
    PhilipsAccount.h PhilipsAccount.cpp
    PurifierLink.h PurifierLink.cpp
    RoomControl.h RoomControl.cpp
)
target_include_directories(frandsentv-room PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(frandsentv-room PUBLIC Qt6::Core Qt6::DBus Qt6::Network Qt6::WebSockets)

# Only when this folder is built on its own: cmake -S room -B build-room
if(PROJECT_IS_TOP_LEVEL)
    enable_testing()
    find_package(Qt6 6.7 REQUIRED COMPONENTS Test)
    qt_add_executable(tst_room tests/tst_room.cpp tests/FakeBluez.h tests/FakePhilips.h)
    target_link_libraries(tst_room PRIVATE frandsentv-room Qt6::Test)
    # A private message bus, so the tests never touch the real Bluetooth
    add_test(NAME room COMMAND dbus-run-session -- $<TARGET_FILE:tst_room>)
    set_tests_properties(room PROPERTIES TIMEOUT 60 ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()
