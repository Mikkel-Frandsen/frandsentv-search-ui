cmake_minimum_required(VERSION 3.21)
project(FrandsenTVSearchDemo LANGUAGES CXX)

# Stand-alone demo of the search page with a mock backend.
# Not part of the FrandsenTV build. See README.md in this folder.

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.7 REQUIRED COMPONENTS Quick QuickControls2)

add_subdirectory(../room room)     # lights and air purifier

qt_add_executable(search-demo main.cpp MockBackend.h MockBackend.cpp)
target_link_libraries(search-demo PRIVATE Qt6::Quick Qt6::QuickControls2 frandsentv-room)
# QML is read from the source folder, so QML changes only need a restart
target_compile_definitions(search-demo PRIVATE DEMO_DIR="${CMAKE_CURRENT_SOURCE_DIR}")

# ctest: the QML tests in ../tests, run with Qt's own test runner
enable_testing()
find_program(QMLTESTRUNNER NAMES qmltestrunner6 qmltestrunner
    HINTS "${QT6_INSTALL_PREFIX}/${QT6_INSTALL_BINS}" /usr/lib/qt6/bin)
if(QMLTESTRUNNER)
    add_test(NAME search COMMAND ${QMLTESTRUNNER} 
        -import "${CMAKE_CURRENT_SOURCE_DIR}/stubs" -input "${CMAKE_CURRENT_SOURCE_DIR}/../tests")
    set_tests_properties(search PROPERTIES TIMEOUT 120 ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
endif()
