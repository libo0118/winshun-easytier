cmake_minimum_required(VERSION 3.24)
project(EasyTierPlugin VERSION 0.3.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.12 REQUIRED COMPONENTS Core Gui Qml Quick)
if(NOT Qt6_VERSION VERSION_LESS "6.13.0")
    message(FATAL_ERROR "The host Qt contract is pinned to Qt 6.12.x")
endif()

qt_standard_project_setup()
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)

add_compile_definitions(NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE)
if(MSVC)
    add_compile_options(/utf-8 /EHsc /W3)
endif()

add_library(easytier_core STATIC
    src/core/EasyTierModels.h
    src/core/EasyTierModels.cpp
    src/ffi/EasyTierFfiBridge.h
    src/ffi/EasyTierFfiBridge.cpp
    src/core/LanDetector.h
    src/core/LanDetector.cpp
    src/core/ThemeData.h
    src/ui/ThemeObject.h
    src/ui/ThemeObject.cpp
)
target_include_directories(easytier_core PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(easytier_core PUBLIC
    Qt6::Core
    Qt6::Gui
    ws2_32
    iphlpapi
)
if(MSVC)
    set_target_properties(easytier_core PROPERTIES
        MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL"
    )
endif()

qt_add_executable(EasyTierPlugin WIN32
    src/main.cpp
    src/protocol/Protocol.h
    src/protocol/Protocol.cpp
    src/ui/NetworkListModel.h
    src/ui/NetworkListModel.cpp
    src/ui/PeerListModel.h
    src/ui/PeerListModel.cpp
    src/ui/EventListModel.h
    src/ui/EventListModel.cpp
    src/ui/AppController.h
    src/ui/AppController.cpp
    assets/app.rc
)
target_include_directories(EasyTierPlugin PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(EasyTierPlugin PRIVATE
    easytier_core
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    user32
    shell32
    comdlg32
    ole32
    advapi32
)
if(MSVC)
    target_link_options(EasyTierPlugin PRIVATE /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup)
    set_target_properties(EasyTierPlugin PROPERTIES
        MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL"
    )
endif()

qt_add_resources(EasyTierPlugin "et_icons"
    PREFIX "/et"
    BASE "assets"
    FILES assets/icon.png
)

qt_add_resources(EasyTierPlugin "et_qml"
    PREFIX "/et"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES
        qml/MainWindow.qml
        qml/UiControls.qml
        qml/StatusView.qml
        qml/ConfigView.qml
        qml/TomlEditorView.qml
        qml/RemoteServerView.qml
        qml/AutoBypassView.qml
        qml/VpnPortalDialog.qml
        qml/AboutDialog.qml
)

option(BUILD_TESTS "Build unit tests" ON)
if(BUILD_TESTS)
    qt_add_executable(easytier_tests
        tests/CoreTests.cpp
    )
    target_include_directories(easytier_tests PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(easytier_tests PRIVATE
        easytier_core
        Qt6::Core
        Qt6::Gui
    )
    if(MSVC)
        set_target_properties(easytier_tests PROPERTIES
            MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL"
        )
    endif()
endif()
