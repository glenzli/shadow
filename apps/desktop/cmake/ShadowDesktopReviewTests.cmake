# Review models, evidence/decision workflows, Library coordinators, and
# packaged Review collection/profile contracts.
    add_executable(
        shadow-review-diagnostic-log-test
        tests/review_diagnostic_log_test.cpp
        src/review_diagnostic_log.hpp
    )
    target_compile_features(shadow-review-diagnostic-log-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-review-diagnostic-log-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-diagnostic-log-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(shadow-review-diagnostic-log-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-review-diagnostic-log-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-review-diagnostic-log COMMAND shadow-review-diagnostic-log-test)

    add_executable(
        shadow-review-large-library-scale-test
        tests/review_large_library_scale_test.cpp
        src/review_model.cpp
        src/review_visual_request.cpp
        src/review_gallery_grouping_controller.cpp
        src/justified_review_layout_model.cpp
    )
    target_compile_features(shadow-review-large-library-scale-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-review-large-library-scale-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-large-library-scale-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(shadow-review-large-library-scale-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-review-large-library-scale-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-large-library-scale
        COMMAND shadow-review-large-library-scale-test
    )
    set_tests_properties(
        shadow-desktop-review-large-library-scale
        PROPERTIES TIMEOUT 180 LABELS "scale"
    )

    add_executable(
        shadow-review-visual-request-contract-test
        tests/review_visual_request_contract_test.cpp
        src/review_visual_request.cpp
    )
    target_compile_features(
        shadow-review-visual-request-contract-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-visual-request-contract-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-visual-request-contract-test
        PRIVATE Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-review-visual-request-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-visual-request-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-visual-request-contract
        COMMAND shadow-review-visual-request-contract-test
    )

    add_executable(
        shadow-review-photo-inspection-session-test
        tests/review_photo_inspection_session_test.cpp
        src/review_photo_inspection_session.hpp
    )
    target_compile_features(
        shadow-review-photo-inspection-session-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-photo-inspection-session-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-photo-inspection-session-test
        PRIVATE Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-review-photo-inspection-session-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-photo-inspection-session-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-photo-inspection-session
        COMMAND shadow-review-photo-inspection-session-test
    )

    add_executable(
        shadow-review-photo-inspection-coordinator-test
        tests/review_photo_inspection_coordinator_test.cpp
        ${SHADOW_DESKTOP_EDIT_SETTINGS_PROJECTION_SOURCES}
        src/review_photo_inspection_coordinator.cpp
        src/review_photo_inspection_coordinator.hpp
        src/review_photo_inspection_session.hpp
        src/desktop_backend.cpp
        src/desktop_backend.hpp
        src/folder_scan_backend.cpp
        src/folder_scan_backend.hpp
        src/photo_inspection_projection.cpp
        src/photo_inspection_projection.hpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(
        shadow-review-photo-inspection-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-photo-inspection-coordinator-test
        PRIVATE
            "${CMAKE_CURRENT_SOURCE_DIR}/src"
            "${SHADOW_CXXBRIDGE_INCLUDE_DIRECTORY}"
    )
    target_link_libraries(
        shadow-review-photo-inspection-coordinator-test
        PRIVATE
            shadow-desktop-export-backend
            Qt6::Concurrent
    )
    add_dependencies(
        shadow-review-photo-inspection-coordinator-test
        shadow-desktop-rust-build
    )
    if(MSVC)
        target_compile_options(
            shadow-review-photo-inspection-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-photo-inspection-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-photo-inspection-coordinator
        COMMAND shadow-review-photo-inspection-coordinator-test
    )

    add_executable(
        shadow-review-focus-detail-coordinator-test
        tests/review_focus_detail_coordinator_test.cpp
        ${SHADOW_DESKTOP_EDIT_SETTINGS_PROJECTION_SOURCES}
        src/review_focus_detail_coordinator.cpp
        src/review_focus_detail_coordinator.hpp
        src/review_focus_detail_provider.cpp
        src/review_focus_detail_provider.hpp
        src/edit_task_runner.cpp
        src/edit_performance_diagnostics.cpp
        src/desktop_backend.cpp
        src/desktop_backend_document.cpp
        src/desktop_backend.hpp
        src/desktop_backend_edit.cpp
        src/backend/rust_owned_edit_preview_frame.cpp
        src/backend/rust_owned_edit_preview_frame.hpp
        src/folder_scan_backend.cpp
        src/folder_scan_backend.hpp
        src/photo_inspection_projection.cpp
        src/photo_inspection_projection.hpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(
        shadow-review-focus-detail-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-focus-detail-coordinator-test
        PRIVATE
            "${CMAKE_CURRENT_SOURCE_DIR}/src"
            "${SHADOW_CXXBRIDGE_INCLUDE_DIRECTORY}"
    )
    target_link_libraries(
        shadow-review-focus-detail-coordinator-test
        PRIVATE
            shadow-desktop-export-backend
            Qt6::Concurrent
            Qt6::Quick
    )
    add_dependencies(
        shadow-review-focus-detail-coordinator-test
        shadow-desktop-rust-build
    )
    if(MSVC)
        target_compile_options(
            shadow-review-focus-detail-coordinator-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-focus-detail-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-focus-detail-coordinator
        COMMAND shadow-review-focus-detail-coordinator-test
    )

    add_executable(
        shadow-review-model-test
        tests/review_model_test.cpp
        tests/review_model/review_model_fixture.hpp
        tests/review_model/role_projection_contract.cpp
        tests/review_model/state_projection_contract.cpp
        tests/review_model/visual_generation_contract.cpp
        tests/review_model/item_projection_contract.cpp
        tests/review_model/snapshot_membership_contract.cpp
        tests/review_model/remote_library_projection_contract.cpp
        src/review_model.cpp
        src/review_visual_request.cpp
    )
    target_compile_features(shadow-review-model-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-review-model-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-model-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(shadow-review-model-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-review-model-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-review-model COMMAND shadow-review-model-test)

    add_executable(
        shadow-library-source-quick-probe-test
        tests/library_source_quick_probe_test.cpp
        src/library_source_quick_probe.cpp
        src/library_source_quick_probe.hpp
    )
    target_compile_features(shadow-library-source-quick-probe-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-library-source-quick-probe-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-library-source-quick-probe-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-library-source-quick-probe-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-library-source-quick-probe-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-library-source-quick-probe
        COMMAND shadow-library-source-quick-probe-test
    )

    add_executable(
        shadow-review-source-availability-monitor-test
        tests/review_source_availability_monitor_test.cpp
        src/review_source_availability_monitor.cpp
        src/review_source_availability_monitor.hpp
        src/review_model.cpp
        src/review_model.hpp
        src/review_visual_request.cpp
        src/review_visual_request.hpp
    )
    target_compile_features(
        shadow-review-source-availability-monitor-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-source-availability-monitor-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-source-availability-monitor-test
        PRIVATE Qt6::Concurrent Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-review-source-availability-monitor-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-source-availability-monitor-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-source-availability-monitor
        COMMAND shadow-review-source-availability-monitor-test
    )

    add_executable(
        shadow-review-remote-library-coordinator-test
        tests/review_remote_library_coordinator_test.cpp
        src/remote_library_connection_store.cpp
        src/remote_library_connection_store.hpp
        src/remote_photo_aggregation.cpp
        src/remote_photo_aggregation.hpp
        src/review_remote_library_coordinator.cpp
        src/review_remote_library_coordinator.hpp
        src/review_model.cpp
        src/review_model.hpp
        src/review_visual_request.cpp
        src/review_visual_request.hpp
        ${SHADOW_SECURE_SECRET_STORE_SOURCES}
        src/secure_secret_store.hpp
    )
    target_compile_features(
        shadow-review-remote-library-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-remote-library-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-remote-library-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-review-remote-library-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-remote-library-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-remote-library-coordinator
        COMMAND shadow-review-remote-library-coordinator-test
    )

    add_executable(
        shadow-review-filter-model-test
        tests/review_filter_model_test.cpp
        src/review_filter_model.cpp
        src/review_filter_model.hpp
        src/review_model.cpp
        src/review_model.hpp
        src/review_visual_request.cpp
        src/review_visual_request.hpp
    )
    target_compile_features(
        shadow-review-filter-model-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-filter-model-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-filter-model-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-review-filter-model-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-filter-model-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-filter-model
        COMMAND shadow-review-filter-model-test
    )

    add_executable(
        shadow-justified-review-layout-model-test
        tests/justified_review_layout_model_test.cpp
        src/justified_review_layout_model.cpp
        src/justified_review_layout_model.hpp
        src/review_model.cpp
        src/review_model.hpp
        src/review_visual_request.cpp
        src/review_visual_request.hpp
    )
    target_compile_features(
        shadow-justified-review-layout-model-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-justified-review-layout-model-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-justified-review-layout-model-test
        PRIVATE Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-justified-review-layout-model-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-justified-review-layout-model-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-justified-review-layout-model
        COMMAND shadow-justified-review-layout-model-test
    )

    add_executable(
        shadow-review-gallery-grouping-controller-test
        tests/review_gallery_grouping_controller_test.cpp
        src/review_gallery_grouping_controller.cpp
        src/review_gallery_grouping_controller.hpp
    )
    target_compile_features(
        shadow-review-gallery-grouping-controller-test PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-gallery-grouping-controller-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-gallery-grouping-controller-test PRIVATE Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-review-gallery-grouping-controller-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-gallery-grouping-controller-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-gallery-grouping-controller
        COMMAND shadow-review-gallery-grouping-controller-test
    )

    add_executable(
        shadow-review-gallery-section-navigator-test
        tests/review_gallery_section_navigator_test.cpp
    )
    target_compile_features(
        shadow-review-gallery-section-navigator-test PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-review-gallery-section-navigator-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test
    )
    qt_add_qml_module(
        shadow-review-gallery-section-navigator-test
        URI Shadow.ReviewGallerySectionNavigatorContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ReviewGallerySectionNavigator.qml
            qml/Theme.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-review-gallery-section-navigator-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-gallery-section-navigator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-gallery-section-navigator
        COMMAND shadow-review-gallery-section-navigator-test
    )
    set_tests_properties(
        shadow-desktop-review-gallery-section-navigator
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-review-evidence-session-test
        tests/review_evidence_session_test.cpp
        src/review_evidence_session.hpp
    )
    target_compile_features(shadow-review-evidence-session-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-review-evidence-session-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-evidence-session-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-review-evidence-session-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-evidence-session-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-evidence-session
        COMMAND shadow-review-evidence-session-test
    )

    add_executable(
        shadow-review-comparison-coordinator-test
        tests/review_comparison_coordinator_test.cpp
        tests/review_comparison_coordinator/comparison_backend_fixture.hpp
        tests/review_comparison_coordinator/evidence_lifecycle_contract.cpp
        tests/review_comparison_coordinator/failure_lifetime_contract.cpp
        tests/review_comparison_coordinator/presentation_contract.cpp
        tests/review_comparison_coordinator/receipt_validation_contract.cpp
        src/review_comparison_coordinator.cpp
        src/review_comparison_coordinator.hpp
        src/review_evidence_session.hpp
    )
    target_compile_features(
        shadow-review-comparison-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-comparison-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-comparison-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-comparison-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-comparison-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-comparison-coordinator
        COMMAND shadow-review-comparison-coordinator-test
    )

    add_executable(
        shadow-review-decision-coordinator-test
        tests/review_decision_coordinator_test.cpp
        tests/review_decision_coordinator/decision_coordinator_fixture.hpp
        tests/review_decision_coordinator/admission_projection_contract.cpp
        tests/review_decision_coordinator/failure_undo_contract.cpp
        tests/review_decision_coordinator/lifetime_contract.cpp
        src/review_decision_coordinator.cpp
        src/review_decision_coordinator.hpp
        src/review_decision_session.hpp
    )
    target_compile_features(
        shadow-review-decision-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-decision-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-decision-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-decision-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-decision-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-decision-coordinator
        COMMAND shadow-review-decision-coordinator-test
    )

    add_executable(
        shadow-review-source-health-coordinator-test
        tests/review_source_health_coordinator_test.cpp
        tests/review_source_health_coordinator/source_health_fixture.hpp
        tests/review_source_health_coordinator/source_health_refresh_contract.cpp
        tests/review_source_health_coordinator/missing_location_review_contract.cpp
        tests/review_source_health_coordinator/relink_lifetime_contract.cpp
        src/review_source_health_coordinator.cpp
        src/review_source_health_coordinator.hpp
        src/library_source_quick_probe.cpp
        src/library_source_quick_probe.hpp
    )
    target_compile_features(
        shadow-review-source-health-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-source-health-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-source-health-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-source-health-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-source-health-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-source-health-coordinator
        COMMAND shadow-review-source-health-coordinator-test
    )

    add_executable(
        shadow-review-library-album-coordinator-test
        tests/review_library_album_coordinator_test.cpp
        tests/review_library_album_coordinator/library_album_fixture.hpp
        tests/review_library_album_coordinator/album_lifecycle_contract.cpp
        tests/review_library_album_coordinator/refresh_failure_lifetime_contract.cpp
        src/review_library_album_coordinator.cpp
        src/review_library_album_coordinator.hpp
    )
    target_compile_features(
        shadow-review-library-album-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-album-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-album-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-album-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-album-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-album-coordinator
        COMMAND shadow-review-library-album-coordinator-test
    )

    add_executable(
        shadow-review-library-keyword-coordinator-test
        tests/review_library_keyword_coordinator_test.cpp
        tests/review_library_keyword_coordinator/library_keyword_fixture.hpp
        tests/review_library_keyword_coordinator/keyword_lifecycle_contract.cpp
        tests/review_library_keyword_coordinator/failure_lifetime_contract.cpp
        src/review_library_keyword_coordinator.cpp
        src/review_library_keyword_coordinator.hpp
    )
    target_compile_features(
        shadow-review-library-keyword-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-keyword-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-keyword-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-keyword-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-keyword-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-keyword-coordinator
        COMMAND shadow-review-library-keyword-coordinator-test
    )

    add_executable(
        shadow-review-library-facet-coordinator-test
        tests/review_library_facet_coordinator_test.cpp
        tests/review_library_facet_coordinator/library_facet_fixture.hpp
        tests/review_library_facet_coordinator/facet_projection_contract.cpp
        tests/review_library_facet_coordinator/coalescing_failure_lifetime_contract.cpp
        src/review_library_facet_coordinator.cpp
        src/review_library_facet_coordinator.hpp
    )
    target_compile_features(
        shadow-review-library-facet-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-facet-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-facet-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-facet-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-facet-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-facet-coordinator
        COMMAND shadow-review-library-facet-coordinator-test
    )

    add_executable(
        shadow-review-travel-collection-coordinator-test
        tests/review_travel_collection_coordinator_test.cpp
        src/review_travel_collection_coordinator.cpp
        src/review_travel_collection_coordinator.hpp
    )
    target_compile_features(
        shadow-review-travel-collection-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-travel-collection-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-travel-collection-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-travel-collection-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-travel-collection-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-travel-collection-coordinator
        COMMAND shadow-review-travel-collection-coordinator-test
    )

    add_executable(
        shadow-review-library-place-resolution-coordinator-test
        tests/review_library_place_resolution_coordinator_test.cpp
        src/review_library_place_resolution_coordinator.cpp
        src/review_library_place_resolution_coordinator.hpp
        src/library_reverse_geocoder.hpp
    )
    target_compile_features(
        shadow-review-library-place-resolution-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-place-resolution-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-place-resolution-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-place-resolution-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-place-resolution-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-place-resolution-coordinator
        COMMAND shadow-review-library-place-resolution-coordinator-test
    )

    add_executable(
        shadow-review-library-map-coordinator-test
        tests/review_library_map_coordinator_test.cpp
        src/review_library_map_coordinator.cpp
        src/review_library_map_coordinator.hpp
    )
    target_compile_features(
        shadow-review-library-map-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-map-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-map-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-map-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-map-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-map-coordinator
        COMMAND shadow-review-library-map-coordinator-test
    )

    add_executable(
        shadow-review-location-completion-coordinator-test
        tests/review_location_completion_coordinator_test.cpp
        src/review_location_completion_coordinator.cpp
        src/review_location_completion_coordinator.hpp
    )
    target_compile_features(
        shadow-review-location-completion-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-location-completion-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-location-completion-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-location-completion-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-location-completion-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-location-completion-coordinator
        COMMAND shadow-review-location-completion-coordinator-test
    )

    add_executable(
        shadow-review-location-reference-coordinator-test
        tests/review_location_reference_coordinator_test.cpp
        src/review_location_reference_coordinator.cpp
        src/review_location_reference_coordinator.hpp
    )
    target_compile_features(
        shadow-review-location-reference-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-location-reference-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-location-reference-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-location-reference-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-location-reference-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-location-reference-coordinator
        COMMAND shadow-review-location-reference-coordinator-test
    )

    add_executable(
        shadow-library-map-location-placement-test
        tests/library_map_location_placement_test.cpp
    )
    target_compile_features(
        shadow-library-map-location-placement-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-library-map-location-placement-test
        PRIVATE Qt6::Core Qt6::Qml
    )
    qt_add_qml_module(
        shadow-library-map-location-placement-test
        URI Shadow.LibraryMapLocationPlacementContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/LibraryMapLocationPlacementState.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-library-map-location-placement-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-library-map-location-placement-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-library-map-location-placement
        COMMAND shadow-library-map-location-placement-test
    )

    add_executable(
        shadow-library-location-batch-state-test
        tests/library_location_batch_state_test.cpp
    )
    target_compile_features(
        shadow-library-location-batch-state-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-library-location-batch-state-test
        PRIVATE Qt6::Core Qt6::Qml
    )
    qt_add_qml_module(
        shadow-library-location-batch-state-test
        URI Shadow.LibraryLocationBatchContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/LibraryLocationBatchState.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-library-location-batch-state-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-library-location-batch-state-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-library-location-batch-state
        COMMAND shadow-library-location-batch-state-test
    )

    add_executable(
        shadow-library-location-batch-dialog-test
        tests/library_location_batch_dialog_test.cpp
    )
    target_compile_features(
        shadow-library-location-batch-dialog-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-library-location-batch-dialog-test
        PRIVATE
            Qt6::Gui
            Qt6::Qml
            Qt6::Quick
            Qt6::QuickControls2
            Qt6::Test
            Qt6::WebView
    )
    qt_add_qml_module(
        shadow-library-location-batch-dialog-test
        URI Shadow.LibraryLocationBatchDialogContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ShadowComboBox.qml
            qml/ShadowTextField.qml
            qml/LibraryLocationBatchDialog.qml
            qml/LibraryLocationBatchState.qml
            qml/LibraryMapPlaceSearch.qml
            qml/LibraryMapProviderOverlay.qml
            qml/LibraryWebMapSurface.qml
            qml/ShadowButton.qml
            qml/ShadowIconButton.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-library-location-batch-dialog-test
        shadow-library-location-batch-dialog-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/close.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-library-location-batch-dialog-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-library-location-batch-dialog-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-library-location-batch-dialog
        COMMAND shadow-library-location-batch-dialog-test
    )
    set_tests_properties(
        shadow-desktop-library-location-batch-dialog
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-library-location-completion-gallery-test
        tests/library_location_completion_gallery_test.cpp
    )
    target_compile_features(
        shadow-library-location-completion-gallery-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-library-location-completion-gallery-test
        PRIVATE
            Qt6::Gui
            Qt6::Qml
            Qt6::Quick
            Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-library-location-completion-gallery-test
        URI Shadow.LibraryLocationCompletionGalleryContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ShadowTextField.qml
            qml/LibraryLocationCompletionGallery.qml
            qml/ShadowButton.qml
            qml/ShadowIconButton.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-library-location-completion-gallery-test
        shadow-library-location-completion-gallery-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES
            icons/add-folder.svg
            icons/back-to-library.svg
            icons/folder-open.svg
            icons/refresh.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-library-location-completion-gallery-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-library-location-completion-gallery-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-library-location-completion-gallery
        COMMAND shadow-library-location-completion-gallery-test
    )
    set_tests_properties(
        shadow-desktop-library-location-completion-gallery
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-review-library-organization-coordinator-test
        tests/review_library_organization_coordinator_test.cpp
        tests/review_library_organization_coordinator/library_organization_fixture.hpp
        tests/review_library_organization_coordinator/mutation_projection_contract.cpp
        tests/review_library_organization_coordinator/failure_lifetime_contract.cpp
        src/review_library_organization_coordinator.cpp
        src/review_library_organization_coordinator.hpp
    )
    target_compile_features(
        shadow-review-library-organization-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-organization-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-organization-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-organization-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-organization-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-organization-coordinator
        COMMAND shadow-review-library-organization-coordinator-test
    )

    add_executable(
        shadow-review-import-coordinator-test
        tests/review_import_coordinator_test.cpp
        tests/review_import_coordinator/import_coordinator_fixture.hpp
        tests/review_import_coordinator/import_progress_contract.cpp
        tests/review_import_coordinator/cancellation_failure_lifetime_contract.cpp
        src/review_import_coordinator.cpp
        src/review_import_coordinator.hpp
    )
    target_compile_features(
        shadow-review-import-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-import-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-import-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-import-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-import-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-import-coordinator
        COMMAND shadow-review-import-coordinator-test
    )

    add_executable(
        shadow-review-library-query-coordinator-test
        tests/review_library_query_coordinator_test.cpp
        tests/review_library_query_coordinator/library_query_fixture.hpp
        tests/review_library_query_coordinator/projection_pagination_contract.cpp
        tests/review_library_query_coordinator/coalescing_failure_lifetime_contract.cpp
        src/review_library_query_coordinator.cpp
        src/review_library_query_coordinator.hpp
        src/review_decision_coordinator.cpp
        src/review_decision_coordinator.hpp
        src/review_model.cpp
        src/review_model.hpp
        src/review_visual_request.cpp
        src/review_visual_request.hpp
    )
    target_compile_features(
        shadow-review-library-query-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-library-query-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-library-query-coordinator-test
        PRIVATE Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-library-query-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-library-query-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-library-query-coordinator
        COMMAND shadow-review-library-query-coordinator-test
    )

    add_executable(
        shadow-review-shared-grade-coordinator-test
        tests/review_shared_grade_coordinator_test.cpp
        tests/review_shared_grade_coordinator/shared_grade_fixture.hpp
        tests/review_shared_grade_coordinator/projection_apply_contract.cpp
        tests/review_shared_grade_coordinator/failure_admission_contract.cpp
        src/review_shared_grade_coordinator.cpp
        src/review_shared_grade_coordinator.hpp
    )
    target_compile_features(
        shadow-review-shared-grade-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-review-shared-grade-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-review-shared-grade-coordinator-test
        PRIVATE Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-review-shared-grade-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-shared-grade-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-shared-grade-coordinator
        COMMAND shadow-review-shared-grade-coordinator-test
    )

    add_executable(
        shadow-review-decision-session-test
        tests/review_decision_session_test.cpp
        src/review_decision_session.hpp
    )
    target_compile_features(shadow-review-decision-session-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-review-decision-session-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-review-decision-session-test PRIVATE Qt6::Gui)
    if(MSVC)
        target_compile_options(
            shadow-review-decision-session-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-decision-session-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-decision-session
        COMMAND shadow-review-decision-session-test
    )

    add_executable(
        shadow-personal-profile-dialog-test
        tests/personal_profile_dialog_test.cpp
        src/personal_profile.cpp
        src/personal_profile.hpp
    )
    target_compile_features(shadow-personal-profile-dialog-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-personal-profile-dialog-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-personal-profile-dialog-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-personal-profile-dialog-test
        URI Shadow.PersonalProfileContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ShadowComboBox.qml
            qml/ShadowTextField.qml
            qml/PersonalProfileDialog.qml
            qml/PersonalLocationSearchField.qml
            qml/PersonalLivingPlacesEditor.qml
            qml/ShadowButton.qml
            qml/ShadowIcon.qml
            qml/ShadowRoundedImage.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-personal-profile-dialog-test
        shadow-personal-profile-dialog-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES
            icons/edit.svg
            icons/location-pin.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-personal-profile-dialog-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-personal-profile-dialog-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-personal-profile-dialog
        COMMAND shadow-personal-profile-dialog-test
    )
    set_tests_properties(
        shadow-desktop-personal-profile-dialog
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-review-daily-collection-test
        tests/review_daily_collection_test.cpp
    )
    target_compile_features(shadow-review-daily-collection-test PRIVATE cxx_std_20)
    target_link_libraries(
        shadow-review-daily-collection-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-review-daily-collection-test
        URI Shadow.DailyCollectionContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ReviewDailyCollection.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-review-daily-collection-test
        shadow-review-daily-collection-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/location-pin.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-review-daily-collection-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-daily-collection-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-daily-collection
        COMMAND shadow-review-daily-collection-test
    )
    set_tests_properties(
        shadow-desktop-review-daily-collection
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-review-travel-collections-test
        tests/review_travel_collections_test.cpp
    )
    target_compile_features(shadow-review-travel-collections-test PRIVATE cxx_std_20)
    target_link_libraries(
        shadow-review-travel-collections-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-review-travel-collections-test
        URI Shadow.TravelCollectionsContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ReviewTravelCollections.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-review-travel-collections-test
        shadow-review-travel-collections-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/map.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-review-travel-collections-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-travel-collections-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-travel-collections
        COMMAND shadow-review-travel-collections-test
    )
    set_tests_properties(
        shadow-desktop-review-travel-collections
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

# Filmstrip preview interaction uses the same packaged view/gesture owners as Precision.
add_executable(shadow-review-decision-flow-contract-test
    tests/review_decision_flow_contract_test.cpp)
target_compile_features(shadow-review-decision-flow-contract-test PRIVATE cxx_std_20)
target_link_libraries(shadow-review-decision-flow-contract-test
    PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Test)
qt_add_qml_module(shadow-review-decision-flow-contract-test
    URI Shadow.ReviewDecisionContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
    QML_FILES qml/ReviewDecisionFlow.qml)
add_test(NAME shadow-desktop-review-decision-flow-contract
    COMMAND shadow-review-decision-flow-contract-test)
set_tests_properties(shadow-desktop-review-decision-flow-contract
    PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30)

add_executable(shadow-review-preview-viewport-contract-test
    tests/review_preview_viewport_contract_test.cpp)
target_compile_features(shadow-review-preview-viewport-contract-test PRIVATE cxx_std_20)
target_link_libraries(shadow-review-preview-viewport-contract-test
    PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test)
qt_add_qml_module(shadow-review-preview-viewport-contract-test
    URI Shadow.ReviewPreviewContract
    VERSION 1.0
    RESOURCE_PREFIX "/qt/qml"
    NO_PLUGIN
    QML_FILES
        qml/ReviewPreviewViewport.qml
        qml/ShadowIcon.qml
        qml/ShadowIconButton.qml
        qml/PrecisionViewportState.qml
        qml/PrecisionCanvasZoomInput.qml
        qml/ShadowButton.qml
        qml/Theme.qml)
qt_add_resources(shadow-review-preview-viewport-contract-test review-preview-icons
    PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
    FILES icons/zoom-in.svg icons/zoom-out.svg icons/fit-view.svg)
add_test(NAME shadow-desktop-review-preview-viewport-contract
    COMMAND shadow-review-preview-viewport-contract-test)
set_tests_properties(shadow-desktop-review-preview-viewport-contract
    PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(shadow-review-filmstrip-selection-contract-test
    tests/review_filmstrip_selection_contract_test.cpp
    src/review_filter_model.cpp src/review_filter_model.hpp
    src/review_model.cpp src/review_model.hpp
    src/review_visual_request.cpp src/review_visual_request.hpp
    src/justified_review_layout_model.cpp src/justified_review_layout_model.hpp)
target_compile_features(shadow-review-filmstrip-selection-contract-test PRIVATE cxx_std_20)
target_include_directories(shadow-review-filmstrip-selection-contract-test
    PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(shadow-review-filmstrip-selection-contract-test
    PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test)
qt_add_qml_module(shadow-review-filmstrip-selection-contract-test
    URI Shadow.ReviewFilmstripContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
    QML_FILES
        qml/ReviewSinglePreview.qml qml/ReviewPreviewViewport.qml
        qml/ReviewDecisionToolbar.qml qml/ReviewPhotoAffinity.qml
        qml/ReviewPhotoContextMenu.qml qml/ReviewSmartCategoryFeedbackPopup.qml
        qml/ShadowCheckBox.qml qml/ShadowMenu.qml qml/ShadowMenuItem.qml
        qml/ShadowRoundedImage.qml qml/ShadowColorLabelButton.qml
        qml/ShadowIcon.qml qml/ShadowIconButton.qml qml/ShadowButton.qml
        qml/PrecisionViewportState.qml qml/PrecisionCanvasZoomInput.qml qml/Theme.qml)
qt_add_resources(shadow-review-filmstrip-selection-contract-test review-filmstrip-icons
    PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
    FILES icons/add-folder.svg
        icons/album-add.svg
        icons/candidate.svg
        icons/check.svg
        icons/chevron-down.svg
        icons/close.svg
        icons/compare.svg
        icons/duplicate.svg
        icons/edit.svg
        icons/export.svg
        icons/fit-view.svg
        icons/grade-node-paste.svg
        icons/grade-node.svg
        icons/heart-filled.svg
        icons/heart.svg
        icons/library-manage.svg
        icons/location-pin.svg
        icons/pick.svg
        icons/refresh.svg
        icons/reject.svg
        icons/source-missing.svg
        icons/star-filled.svg
        icons/star.svg
        icons/tag.svg
        icons/trash.svg
        icons/zoom-in.svg
        icons/zoom-out.svg)
add_test(NAME shadow-desktop-review-filmstrip-selection-contract
    COMMAND shadow-review-filmstrip-selection-contract-test)
set_tests_properties(shadow-desktop-review-filmstrip-selection-contract
    PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30)
