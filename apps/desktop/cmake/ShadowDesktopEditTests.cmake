# Precision edit-session, preview/detail transport, tool interaction, and
# packaged edit-component contracts.
    find_package(Qt6 REQUIRED COMPONENTS Test)
    qt_add_executable(shadow-shared-grade-link-controller-test
        tests/shared_grade_link_controller_test.cpp
        src/shared_grade_link_controller.cpp src/shared_grade_link_controller.hpp
        src/adjustment_transfer_controller.cpp src/adjustment_transfer_controller.hpp
        src/adjustment_transfer_selection.cpp src/adjustment_transfer_selection.hpp
        src/edit_fine_parameter_registry.cpp src/edit_fine_parameter_registry.hpp)
    target_compile_features(shadow-shared-grade-link-controller-test PRIVATE cxx_std_20)
    target_include_directories(shadow-shared-grade-link-controller-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-shared-grade-link-controller-test PRIVATE Qt6::Core Qt6::Gui Qt6::Test Qt6::Concurrent)
    add_test(NAME shadow-desktop-shared-grade-link-controller COMMAND shadow-shared-grade-link-controller-test)
    set_tests_properties(shadow-desktop-shared-grade-link-controller PROPERTIES
        TIMEOUT 40 LABELS "desktop;grading")
    qt_add_executable(shadow-shared-grade-link-panel-test
        tests/shared_grade_link_panel_contract_test.cpp)
    target_compile_features(shadow-shared-grade-link-panel-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-shared-grade-link-panel-test PRIVATE Qt6::Gui Qt6::Test Qt6::Quick Qt6::Qml Qt6::QuickControls2)
    target_compile_definitions(shadow-shared-grade-link-panel-test PRIVATE
        SHADOW_SHARED_GRADE_LINK_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-shared-grade-link-panel-test shadow-desktop-release-translations)
    qt_add_qml_module(shadow-shared-grade-link-panel-test
        URI Shadow.SharedGradeLinkContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES
            qml/SharedGradeLinkPanel.qml qml/SharedGradeLinkDialog.qml
            qml/PrecisionGradeNodeMenus.qml
            qml/LutExportDialog.qml qml/XmpImportDialog.qml qml/ShadowRecipeInterchangeDialog.qml
            qml/ShadowDialog.qml qml/ShadowButton.qml qml/ShadowCheckBox.qml
            qml/ShadowComboBox.qml qml/ShadowTextField.qml qml/ShadowIcon.qml
            qml/ShadowIconButton.qml qml/Theme.qml)
    qt_add_resources(shadow-shared-grade-link-panel-test shared-grade-link-panel-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/close.svg icons/check.svg icons/shared-link.svg icons/chevron-down.svg
            icons/clipboard-list.svg)
    add_test(NAME shadow-desktop-shared-grade-link-panel COMMAND shadow-shared-grade-link-panel-test)
    set_tests_properties(shadow-desktop-shared-grade-link-panel PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic"
        TIMEOUT 40 LABELS "desktop;grading")
    qt_add_executable(shadow-adjustment-transfer-controller-test
        tests/adjustment_transfer_controller_test.cpp
        src/adjustment_transfer_controller.cpp src/adjustment_transfer_controller.hpp
        src/adjustment_transfer_selection.cpp src/adjustment_transfer_selection.hpp
        src/edit_fine_parameter_registry.cpp src/edit_fine_parameter_registry.hpp)
    target_compile_features(shadow-adjustment-transfer-controller-test PRIVATE cxx_std_20)
    target_include_directories(shadow-adjustment-transfer-controller-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-adjustment-transfer-controller-test PRIVATE Qt6::Core Qt6::Gui Qt6::Test Qt6::Concurrent)
    add_test(NAME shadow-desktop-adjustment-transfer-controller COMMAND shadow-adjustment-transfer-controller-test)
    set_tests_properties(shadow-desktop-adjustment-transfer-controller PROPERTIES TIMEOUT 40 LABELS "desktop;grading")
    qt_add_executable(shadow-reference-look-test
        tests/reference_look_test.cpp src/reference_look.cpp src/reference_look_library.cpp)
    target_compile_features(shadow-reference-look-test PRIVATE cxx_std_20)
    target_include_directories(shadow-reference-look-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-reference-look-test PRIVATE Qt6::Gui Qt6::Test)
    add_test(NAME shadow-desktop-reference-look COMMAND shadow-reference-look-test)
    set_tests_properties(shadow-desktop-reference-look PROPERTIES TIMEOUT 20 LABELS "desktop;grading")
    add_executable(shadow-adjustment-reference-light-test
        tests/adjustment_reference_light_test.cpp src/adjustment_reference_light.cpp)
    target_compile_features(shadow-adjustment-reference-light-test PRIVATE cxx_std_20)
    target_include_directories(shadow-adjustment-reference-light-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-adjustment-reference-light-test PRIVATE Qt6::Gui Qt6::Test)
    add_test(NAME shadow-desktop-adjustment-reference-light COMMAND shadow-adjustment-reference-light-test)
    set_tests_properties(shadow-desktop-adjustment-reference-light PROPERTIES TIMEOUT 20 LABELS "desktop;grading")
    qt_add_executable(shadow-lut-export-controller-test
        tests/lut_export_controller_test.cpp
        src/lut_export_controller.cpp src/lut_export_controller.hpp)
    target_compile_features(shadow-lut-export-controller-test PRIVATE cxx_std_20)
    target_include_directories(shadow-lut-export-controller-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-lut-export-controller-test PRIVATE Qt6::Quick Qt6::Qml Qt6::Concurrent)
    qt_add_qml_module(shadow-lut-export-controller-test
        URI Shadow.LutExportContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES
            qml/ShadowDialog.qml
            qml/ShadowComboBox.qml
            qml/ShadowIcon.qml
 qml/LutExportDialog.qml qml/ShadowButton.qml qml/Theme.qml)
    add_test(NAME shadow-desktop-lut-export-controller COMMAND shadow-lut-export-controller-test)
    set_tests_properties(shadow-desktop-lut-export-controller PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30 LABELS "desktop;grading")

    add_executable(
        shadow-xmp-develop-import-test
        tests/xmp_develop_import_test.cpp
        src/xmp_develop_import.cpp
        src/xmp_develop_import.hpp
    )
    target_compile_features(shadow-xmp-develop-import-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-xmp-develop-import-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-xmp-develop-import-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(shadow-xmp-develop-import-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-xmp-develop-import-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-xmp-develop-import
        COMMAND shadow-xmp-develop-import-test
    )

    add_executable(
        shadow-recipe-interchange-contract-test
        tests/shadow_recipe_interchange_contract_test.cpp
    )
    target_compile_features(shadow-recipe-interchange-contract-test PRIVATE cxx_std_20)
    target_compile_definitions(
        shadow-recipe-interchange-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-recipe-interchange-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    qt_add_qml_module(
        shadow-recipe-interchange-contract-test
        URI Shadow.RecipeInterchangeContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ShadowDialog.qml
            qml/ShadowRecipeInterchangeDialog.qml
            qml/ShadowButton.qml
            qml/ShadowIconButton.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-recipe-interchange-contract-test
        shadow-recipe-interchange-contract-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/close.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-recipe-interchange-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-recipe-interchange-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-recipe-interchange-contract
        COMMAND shadow-recipe-interchange-contract-test
    )
    set_tests_properties(
        shadow-desktop-recipe-interchange-contract
        PROPERTIES ENVIRONMENT
            "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic"
    )

    add_executable(
        shadow-edit-interchange-controller-test
        tests/edit_interchange_controller_test.cpp
    )
    target_compile_features(shadow-edit-interchange-controller-test PRIVATE cxx_std_20)
    target_compile_definitions(
        shadow-edit-interchange-controller-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(shadow-edit-interchange-controller-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-edit-interchange-controller-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-interchange-controller-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-interchange-controller
        COMMAND shadow-edit-interchange-controller-test
    )

    add_executable(
        shadow-edit-source-admission-test
        tests/edit_source_admission_test.cpp
        src/edit_source_admission.cpp
        src/edit_source_admission.hpp
    )
    target_compile_features(shadow-edit-source-admission-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-source-admission-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-source-admission-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(shadow-edit-source-admission-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-edit-source-admission-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-source-admission
        COMMAND shadow-edit-source-admission-test
    )

    add_executable(
        shadow-edit-fine-parameter-registry-test
        tests/edit_fine_parameter_registry_test.cpp
        src/edit_fine_parameter_registry.cpp
    )
    target_compile_features(
        shadow-edit-fine-parameter-registry-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-fine-parameter-registry-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-fine-parameter-registry-test
        PRIVATE Qt6::Core Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-fine-parameter-registry-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-fine-parameter-registry-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-fine-parameter-registry
        COMMAND shadow-edit-fine-parameter-registry-test
    )

    add_executable(
        shadow-preview-diagnostics-test
        tests/preview_diagnostics_test.cpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(shadow-preview-diagnostics-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-preview-diagnostics-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-preview-diagnostics-test PRIVATE Qt6::Gui)
    if(MSVC)
        target_compile_options(shadow-preview-diagnostics-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-preview-diagnostics-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-preview-diagnostics COMMAND shadow-preview-diagnostics-test)

    add_executable(
        shadow-edit-display-scope-task-test
        tests/edit_display_scope_task_test.cpp
        src/edit_display_scope_task.cpp
        src/edit_display_scope_task.hpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(shadow-edit-display-scope-task-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-display-scope-task-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-display-scope-task-test PRIVATE Qt6::Gui)
    if(MSVC)
        target_compile_options(shadow-edit-display-scope-task-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-edit-display-scope-task-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-edit-display-scope-task COMMAND shadow-edit-display-scope-task-test)

    add_executable(
        shadow-edit-work-scheduler-test
        tests/edit_work_scheduler_test.cpp
        src/edit_work_scheduler.cpp
        src/edit_work_scheduler.hpp
        src/edit_display_scope_task.cpp
        src/edit_display_scope_task.hpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(shadow-edit-work-scheduler-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-work-scheduler-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-work-scheduler-test PRIVATE Qt6::Gui Qt6::Concurrent)
    if(MSVC)
        target_compile_options(shadow-edit-work-scheduler-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-edit-work-scheduler-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-edit-work-scheduler COMMAND shadow-edit-work-scheduler-test)

    add_executable(
        shadow-edit-retouch-donor-selection-test
        tests/edit_retouch_donor_selection_test.cpp
        src/edit_retouch_donor_selection.cpp
        src/edit_retouch_donor_selection.hpp
    )
    target_compile_features(
        shadow-edit-retouch-donor-selection-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-retouch-donor-selection-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-retouch-donor-selection-test
        PRIVATE Qt6::Core
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-retouch-donor-selection-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-retouch-donor-selection-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-retouch-donor-selection
        COMMAND shadow-edit-retouch-donor-selection-test
    )

    add_executable(shadow-edit-history-test tests/edit_history_test.cpp)
    target_compile_features(shadow-edit-history-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-history-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    if(MSVC)
        target_compile_options(shadow-edit-history-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-edit-history-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-edit-history COMMAND shadow-edit-history-test)

    add_executable(shadow-edit-history-snapshot-test tests/edit_history_snapshot_test.cpp)
    target_compile_features(shadow-edit-history-snapshot-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-history-snapshot-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-edit-history-snapshot-test PRIVATE Qt6::Core Qt6::Gui)
    add_test(NAME shadow-desktop-edit-history-snapshot COMMAND shadow-edit-history-snapshot-test)

    add_executable(
        shadow-edit-history-restore-projection-test
        tests/edit_history_restore_projection_test.cpp
        src/edit_history_restore_projection.cpp
        src/edit_history_restore_projection.hpp
        src/edit_stack.hpp
    )
    target_compile_features(
        shadow-edit-history-restore-projection-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-history-restore-projection-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-history-restore-projection-test
        PRIVATE Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-history-restore-projection-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-history-restore-projection-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-history-restore-projection
        COMMAND shadow-edit-history-restore-projection-test
    )

    add_executable(
        shadow-edit-mask-component-mutation-test
        tests/edit_mask_component_mutation_test.cpp
        src/edit_mask_component_mutation.hpp
    )
    target_compile_features(
        shadow-edit-mask-component-mutation-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-mask-component-mutation-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-mask-component-mutation-test
        PRIVATE Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-mask-component-mutation-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-mask-component-mutation-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-mask-component-mutation
        COMMAND shadow-edit-mask-component-mutation-test
    )

    add_executable(
        shadow-edit-stack-test
        tests/edit_stack_test.cpp
        src/edit_stack.hpp
    )
    target_compile_features(shadow-edit-stack-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-stack-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-stack-test PRIVATE Qt6::Gui)
    if(MSVC)
        target_compile_options(shadow-edit-stack-test PRIVATE /W4 /permissive-)
    else()
        target_compile_options(
            shadow-edit-stack-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(NAME shadow-desktop-edit-stack COMMAND shadow-edit-stack-test)

    add_executable(
        shadow-lut-preview-provider-test
        tests/lut_preview_provider_test.cpp
        src/lut_preview_provider.cpp
        src/lut_preview_provider.hpp
    )
    target_compile_features(shadow-lut-preview-provider-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-lut-preview-provider-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-lut-preview-provider-test
        PRIVATE Qt6::Quick Shadow::Image
    )
    if(MSVC)
        target_compile_options(
            shadow-lut-preview-provider-test PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-lut-preview-provider-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-lut-preview-provider
        COMMAND shadow-lut-preview-provider-test
    )

    add_executable(
        shadow-tone-curve-point-model-test
        tests/tone_curve_point_model_test.cpp
        src/tone_curve_point_model.cpp
        src/tone_curve_point_model.hpp
    )
    target_compile_features(shadow-tone-curve-point-model-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-tone-curve-point-model-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-tone-curve-point-model-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-tone-curve-point-model-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-tone-curve-point-model-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-tone-curve-point-model
        COMMAND shadow-tone-curve-point-model-test
    )

    add_executable(
        shadow-edit-version-presentation-test
        tests/edit_version_presentation_test.cpp
        src/edit_version_model.cpp
        src/edit_version_presentation.cpp
    )
    target_compile_features(shadow-edit-version-presentation-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-version-presentation-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-version-presentation-test PRIVATE Qt6::Gui)
    if(MSVC)
        target_compile_options(
            shadow-edit-version-presentation-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-version-presentation-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-version-presentation
        COMMAND shadow-edit-version-presentation-test
    )

    add_executable(shadow-edit-before-preview-state-test tests/edit_before_preview_state_test.cpp)
    target_compile_features(shadow-edit-before-preview-state-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-before-preview-state-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-edit-before-preview-state-test PRIVATE Qt6::Gui)
    add_test(NAME shadow-desktop-edit-before-preview-state COMMAND shadow-edit-before-preview-state-test)

    set(SHADOW_EDIT_PREVIEW_PROVIDER_TEST_SOURCES
        src/edit_mask_coverage_store.cpp
        ${SHADOW_EDIT_PREVIEW_TEXTURE_FACTORY_SOURCE}
        src/edit_preview_presentation_context.cpp
        src/edit_preview_provider.cpp
        src/edit_preview_store.cpp
    )
    add_executable(
        shadow-edit-preview-contract-test
        tests/edit_preview_contract_test.cpp
        ${SHADOW_EDIT_PREVIEW_PROVIDER_TEST_SOURCES}
    )
    target_compile_features(shadow-edit-preview-contract-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-preview-contract-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-preview-contract-test PRIVATE Qt6::Quick)
    if(MSVC)
        target_compile_options(
            shadow-edit-preview-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-preview-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-preview-contract
        COMMAND shadow-edit-preview-contract-test
    )

    add_executable(
        shadow-edit-preview-presentation-context-contract-test
        tests/edit_preview_presentation_context_contract_test.cpp
        src/edit_preview_presentation_context.cpp
    )
    target_compile_features(
        shadow-edit-preview-presentation-context-contract-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-preview-presentation-context-contract-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-preview-presentation-context-contract-test
        PRIVATE Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-preview-presentation-context-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-preview-presentation-context-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-preview-presentation-context-contract
        COMMAND shadow-edit-preview-presentation-context-contract-test
    )

    add_executable(
        shadow-edit-preview-texture-item-contract-test
        tests/edit_preview_texture_item_contract_test.cpp
        ${SHADOW_EDIT_PREVIEW_TEXTURE_FACTORY_SOURCE}
        src/edit_preview_liquify_mesh.cpp
        src/edit_preview_presentation_context.cpp
        src/edit_preview_presentation_registry.cpp
        src/edit_preview_store.cpp
        src/edit_preview_texture_item.cpp
    )
    target_compile_features(
        shadow-edit-preview-texture-item-contract-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-preview-texture-item-contract-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-preview-texture-item-contract-test
        PRIVATE Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-preview-texture-item-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-preview-texture-item-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-preview-texture-item-contract
        COMMAND shadow-edit-preview-texture-item-contract-test
    )

    add_executable(
        shadow-edit-preview-liquify-mesh-test
        tests/edit_preview_liquify_mesh_test.cpp
        src/edit_preview_liquify_mesh.cpp
    )
    target_compile_features(
        shadow-edit-preview-liquify-mesh-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-preview-liquify-mesh-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-preview-liquify-mesh-test
        PRIVATE Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-preview-liquify-mesh-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-preview-liquify-mesh-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-preview-liquify-mesh
        COMMAND shadow-edit-preview-liquify-mesh-test
    )

    add_executable(
        shadow-edit-mask-coverage-store-contract-test
        tests/edit_mask_coverage_store_contract_test.cpp
        ${SHADOW_EDIT_PREVIEW_PROVIDER_TEST_SOURCES}
    )
    target_compile_features(
        shadow-edit-mask-coverage-store-contract-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-mask-coverage-store-contract-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-mask-coverage-store-contract-test
        PRIVATE Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-mask-coverage-store-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-mask-coverage-store-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-mask-coverage-store-contract
        COMMAND shadow-edit-mask-coverage-store-contract-test
    )

    add_executable(
        shadow-backend-edit-settings-projection-test
        tests/backend_edit_settings_projection_test.cpp
        ${SHADOW_DESKTOP_EDIT_SETTINGS_PROJECTION_SOURCES}
    )
    target_compile_features(
        shadow-backend-edit-settings-projection-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-backend-edit-settings-projection-test
        PRIVATE
            "${CMAKE_CURRENT_SOURCE_DIR}/src"
            "${SHADOW_CXXBRIDGE_INCLUDE_DIRECTORY}"
    )
    target_link_libraries(
        shadow-backend-edit-settings-projection-test
        PRIVATE shadow-desktop-export-backend
    )
    add_dependencies(
        shadow-backend-edit-settings-projection-test
        shadow-desktop-rust-build
    )
    if(MSVC)
        target_compile_options(
            shadow-backend-edit-settings-projection-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-backend-edit-settings-projection-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-backend-edit-settings-projection
        COMMAND shadow-backend-edit-settings-projection-test
    )

    add_executable(
        shadow-backend-raw-foundation-projection-test
        tests/backend_raw_foundation_projection_test.cpp
        src/backend/raw_foundation_projection.cpp
        src/backend/raw_foundation_projection.hpp
        src/desktop_backend.cpp
        src/desktop_backend.hpp
        src/desktop_backend_library.cpp
        src/desktop_backend_raw_foundation.cpp
        src/folder_scan_backend.cpp
        src/folder_scan_backend.hpp
        src/photo_inspection_projection.cpp
        src/photo_inspection_projection.hpp
        src/preview_diagnostics.cpp
        src/preview_diagnostics.hpp
    )
    target_compile_features(
        shadow-backend-raw-foundation-projection-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-backend-raw-foundation-projection-test
        PRIVATE
            "${CMAKE_CURRENT_SOURCE_DIR}/src"
            "${SHADOW_CXXBRIDGE_INCLUDE_DIRECTORY}"
    )
    target_link_libraries(
        shadow-backend-raw-foundation-projection-test
        PRIVATE shadow-desktop-export-backend
    )
    add_dependencies(
        shadow-backend-raw-foundation-projection-test
        shadow-desktop-rust-build
    )
    if(MSVC)
        target_compile_options(
            shadow-backend-raw-foundation-projection-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-backend-raw-foundation-projection-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-backend-raw-foundation-projection
        COMMAND shadow-backend-raw-foundation-projection-test
    )

    add_executable(
        shadow-edit-liquify-coordinates-test
        tests/edit_liquify_coordinates_test.cpp
        src/edit_liquify_coordinates.cpp
        src/edit_liquify_coordinates.hpp
    )
    add_executable(shadow-edit-retouch-coordinates-test
        tests/edit_retouch_coordinates_test.cpp
        src/edit_retouch_coordinates.cpp)
    target_compile_features(shadow-edit-retouch-coordinates-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-retouch-coordinates-test PRIVATE src)
    target_link_libraries(shadow-edit-retouch-coordinates-test PRIVATE Qt6::Gui Shadow::Image)
    add_test(NAME shadow-desktop-edit-retouch-coordinates COMMAND shadow-edit-retouch-coordinates-test)
    target_compile_features(
        shadow-edit-liquify-coordinates-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-liquify-coordinates-test
        PRIVATE src
    )
    target_link_libraries(
        shadow-edit-liquify-coordinates-test
        PRIVATE Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-liquify-coordinates-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-liquify-coordinates-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-liquify-coordinates
        COMMAND shadow-edit-liquify-coordinates-test
    )

    add_executable(
        shadow-review-selection-state-contract-test
        tests/review_selection_state_contract_test.cpp
    )
    target_compile_features(
        shadow-review-selection-state-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-review-selection-state-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-review-selection-state-contract-test
        PRIVATE Qt6::Core Qt6::Qml
    )
    if(MSVC)
        target_compile_options(
            shadow-review-selection-state-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-selection-state-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-selection-state-contract
        COMMAND shadow-review-selection-state-contract-test
    )

    add_executable(
        shadow-review-comparison-state-contract-test
        tests/review_comparison_state_contract_test.cpp
    )
    target_compile_features(
        shadow-review-comparison-state-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-review-comparison-state-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-review-comparison-state-contract-test
        PRIVATE Qt6::Core Qt6::Qml
    )
    if(MSVC)
        target_compile_options(
            shadow-review-comparison-state-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-comparison-state-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-comparison-state-contract
        COMMAND shadow-review-comparison-state-contract-test
    )

    add_executable(
        shadow-review-culling-state-contract-test
        tests/review_culling_state_contract_test.cpp
    )
    target_compile_features(
        shadow-review-culling-state-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-review-culling-state-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-review-culling-state-contract-test
        PRIVATE Qt6::Core Qt6::Qml
    )
    if(MSVC)
        target_compile_options(
            shadow-review-culling-state-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-culling-state-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-culling-state-contract
        COMMAND shadow-review-culling-state-contract-test
    )

    add_executable(
        shadow-review-culling-arena-test
        tests/review_culling_arena_test.cpp
    )
    target_compile_features(
        shadow-review-culling-arena-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-review-culling-arena-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-review-culling-arena-test
        URI Shadow.ReviewCullingArenaContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/ReviewCullingArena.qml
            qml/ReviewPreviewViewport.qml
            qml/PrecisionViewportState.qml
            qml/PrecisionCanvasZoomInput.qml
            qml/ShadowButton.qml
            qml/ShadowCheckBox.qml
            qml/ShadowIconButton.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-review-culling-arena-test culling_arena_icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES
            icons/clear.svg
            icons/zoom-out.svg
            icons/zoom-in.svg
            icons/fit-view.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-review-culling-arena-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-review-culling-arena-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-review-culling-arena
        COMMAND shadow-review-culling-arena-test
    )
    set_tests_properties(
        shadow-desktop-review-culling-arena
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-autosave-failure-recovery-contract-test
        tests/autosave_failure_recovery_contract_test.cpp
    )
    target_compile_features(
        shadow-autosave-failure-recovery-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-autosave-failure-recovery-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-autosave-failure-recovery-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-autosave-failure-recovery-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-autosave-failure-recovery-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-autosave-failure-recovery-contract
        COMMAND shadow-autosave-failure-recovery-contract-test
    )
    set_tests_properties(
        shadow-desktop-autosave-failure-recovery-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-edit-persistence-task-coordinator-test
        tests/edit_persistence_task_coordinator_test.cpp
        src/edit_persistence_task_coordinator.cpp
        src/edit_persistence_task_coordinator.hpp
    )
    target_compile_features(
        shadow-edit-persistence-task-coordinator-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-persistence-task-coordinator-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(
        shadow-edit-persistence-task-coordinator-test
        PRIVATE Qt6::Core Qt6::Concurrent Qt6::Gui
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-persistence-task-coordinator-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-persistence-task-coordinator-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-persistence-task-coordinator
        COMMAND shadow-edit-persistence-task-coordinator-test
    )

    add_executable(
        shadow-edit-persistence-state-test
        tests/edit_persistence_state_test.cpp
        src/edit_persistence_state.cpp
        src/edit_persistence_state.hpp
    )
    target_compile_features(shadow-edit-persistence-state-test PRIVATE cxx_std_20)
    target_include_directories(
        shadow-edit-persistence-state-test
        PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src"
    )
    target_link_libraries(shadow-edit-persistence-state-test PRIVATE Qt6::Core)
    if(MSVC)
        target_compile_options(
            shadow-edit-persistence-state-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-persistence-state-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-persistence-state
        COMMAND shadow-edit-persistence-state-test
    )

    add_executable(
        shadow-precision-lut-section-contract-test
        tests/precision_lut_section_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-lut-section-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-lut-section-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-lut-section-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-lut-section-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-lut-section-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-lut-section-contract
        COMMAND shadow-precision-lut-section-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-lut-section-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-mask-create-menu-contract-test
        tests/precision_mask_create_menu_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-mask-create-menu-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-mask-create-menu-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-mask-create-menu-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-mask-create-menu-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-mask-create-menu-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-mask-create-menu-contract
        COMMAND shadow-precision-mask-create-menu-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-mask-create-menu-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-mask-coverage-overlay-contract-test
        tests/precision_mask_coverage_overlay_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-mask-coverage-overlay-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-mask-coverage-overlay-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    qt_add_qml_module(
        shadow-precision-mask-coverage-overlay-contract-test
        URI Shadow.MaskCoverageContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionMaskCoverageOverlay.qml
            qml/Theme.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-mask-coverage-overlay-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-mask-coverage-overlay-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-mask-coverage-overlay-contract
        COMMAND shadow-precision-mask-coverage-overlay-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-mask-coverage-overlay-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-retouch-tools-contract-test
        tests/precision_retouch_tools_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-retouch-tools-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-retouch-tools-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-retouch-tools-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-retouch-tools-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-retouch-tools-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-retouch-tools-contract
        COMMAND shadow-precision-retouch-tools-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-retouch-tools-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-geometry-tools-contract-test
        tests/precision_geometry_tools_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-geometry-tools-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-geometry-tools-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-geometry-tools-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-geometry-tools-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-geometry-tools-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-geometry-tools-contract
        COMMAND shadow-precision-geometry-tools-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-geometry-tools-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-edit-ai-mask-prompt-state-test
        tests/edit_ai_mask_prompt_state_test.cpp
        src/edit_ai_mask_prompt_state.cpp
        src/edit_ai_mask_prompt_state.hpp
    )
    target_compile_features(
        shadow-edit-ai-mask-prompt-state-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-ai-mask-prompt-state-test
        PRIVATE src
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-ai-mask-prompt-state-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-ai-mask-prompt-state-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-ai-mask-prompt-state
        COMMAND shadow-edit-ai-mask-prompt-state-test
    )

    add_executable(
        shadow-edit-raw-foundation-state-test
        tests/edit_raw_foundation_state_test.cpp
        src/edit_raw_foundation_state.cpp
        src/edit_raw_foundation_state.hpp
    )
    target_compile_features(
        shadow-edit-raw-foundation-state-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-edit-raw-foundation-state-test
        PRIVATE src
    )
    if(MSVC)
        target_compile_options(
            shadow-edit-raw-foundation-state-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-edit-raw-foundation-state-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-edit-raw-foundation-state
        COMMAND shadow-edit-raw-foundation-state-test
    )

    add_executable(
        shadow-precision-ai-mask-prompt-overlay-contract-test
        tests/precision_ai_mask_prompt_overlay_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-ai-mask-prompt-overlay-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-ai-mask-prompt-overlay-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    qt_add_qml_module(
        shadow-precision-ai-mask-prompt-overlay-contract-test
        URI Shadow.AiMaskPromptOverlayContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionAiMaskPromptOverlay.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-ai-mask-prompt-overlay-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-ai-mask-prompt-overlay-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-ai-mask-prompt-overlay-contract
        COMMAND shadow-precision-ai-mask-prompt-overlay-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-ai-mask-prompt-overlay-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-people-mask-selector-contract-test
        tests/precision_people_mask_selector_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-people-mask-selector-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-people-mask-selector-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-precision-people-mask-selector-contract-test
        URI Shadow.PeopleMaskSelectorContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionPeopleMaskSelector.qml
            qml/Theme.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-people-mask-selector-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-people-mask-selector-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-people-mask-selector-contract
        COMMAND shadow-precision-people-mask-selector-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-people-mask-selector-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-detail-loupe-contract-test
        tests/precision_detail_loupe_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-detail-loupe-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-detail-loupe-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-precision-detail-loupe-contract-test
        URI Shadow.DetailLoupeContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionDetailLoupe.qml
            qml/PrecisionDetailLoupeState.qml
            qml/ShadowButton.qml
            qml/ShadowIcon.qml
            qml/ShadowIconButton.qml
            qml/Theme.qml
    )
    qt_add_resources(
        shadow-precision-detail-loupe-contract-test
        shadow-precision-detail-loupe-contract-test-icons
        PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES
            icons/close.svg
            icons/pin.svg
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-detail-loupe-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-detail-loupe-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-detail-loupe-contract
        COMMAND shadow-precision-detail-loupe-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-detail-loupe-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-raw-foundation-adjustments-contract-test
        tests/precision_raw_foundation_adjustments_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-raw-foundation-adjustments-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-raw-foundation-adjustments-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    )
    qt_add_qml_module(
        shadow-precision-raw-foundation-adjustments-contract-test
        URI Shadow.RawFoundationAdjustmentsContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionFoundationAdjustments.qml
            qml/PrecisionRawDenoiseAdjustments.qml
            qml/ShadowAdjustmentSection.qml
            qml/ShadowButton.qml
            qml/ShadowCheckBox.qml
            qml/ShadowIcon.qml
            qml/ShadowIconButton.qml
            qml/ShadowInlineSlider.qml
            qml/ShadowSlider.qml
            qml/ShadowSwitch.qml
            qml/Theme.qml
            qml/ToneCurveEditor.qml
            qml/ShadowTabButton.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-raw-foundation-adjustments-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-raw-foundation-adjustments-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-raw-foundation-adjustments-contract
        COMMAND shadow-precision-raw-foundation-adjustments-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-raw-foundation-adjustments-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-variant-selector-contract-test
        tests/precision_variant_selector_contract_test.cpp
    )
    target_compile_features(shadow-precision-variant-selector-contract-test PRIVATE cxx_std_20)
    target_compile_definitions(
        shadow-precision-variant-selector-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-variant-selector-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test
    )
    add_test(
        NAME shadow-desktop-precision-variant-selector-contract
        COMMAND shadow-precision-variant-selector-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-variant-selector-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    find_package(Qt6 6.11.1 REQUIRED COMPONENTS Test)
    add_executable(
        shadow-adjustment-controls-contract-test
        tests/shadow_adjustment_controls_contract_test.cpp
    )
    target_compile_features(
        shadow-adjustment-controls-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-adjustment-controls-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-adjustment-controls-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test
    )
    if(MSVC)
        target_compile_options(
            shadow-adjustment-controls-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-adjustment-controls-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-adjustment-controls-contract
        COMMAND shadow-adjustment-controls-contract-test
    )
    set_tests_properties(
        shadow-desktop-adjustment-controls-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-color-mixer-contract-test
        tests/precision_color_mixer_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-color-mixer-contract-test
        PRIVATE cxx_std_20
    )
    target_link_libraries(
        shadow-precision-color-mixer-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test
    )
    qt_add_qml_module(
        shadow-precision-color-mixer-contract-test
        URI Shadow.PrecisionColorMixerContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/HueCurveEditor.qml
            qml/PrecisionColorMixer.qml
            qml/ShadowColorLabelButton.qml
            qml/ShadowAdjustmentSection.qml
            qml/ShadowIcon.qml
            qml/ShadowIconButton.qml
            qml/ShadowInlineSlider.qml
            qml/ShadowSlider.qml
            qml/ShadowTabButton.qml
            qml/Theme.qml
    )
    qt_add_resources(shadow-precision-color-mixer-contract-test color-mixer-contract-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/chevron-down.svg icons/reset-all.svg icons/sliders-horizontal.svg
            icons/color-mixer-colors.svg icons/color-mixer-curves.svg)
    if(MSVC)
        target_compile_options(
            shadow-precision-color-mixer-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-color-mixer-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-color-mixer-contract
        COMMAND shadow-precision-color-mixer-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-color-mixer-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-canvas-status-overlays-contract-test
        tests/precision_canvas_status_overlays_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-canvas-status-overlays-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-canvas-status-overlays-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-canvas-status-overlays-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-canvas-status-overlays-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-canvas-status-overlays-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-canvas-status-overlays-contract
        COMMAND shadow-precision-canvas-status-overlays-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-canvas-status-overlays-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-direct-stroke-interaction-test
        tests/precision_direct_stroke_interaction_test.cpp
        src/edit_stroke_input.cpp
        src/edit_stroke_input.hpp
    )
    target_compile_features(
        shadow-precision-direct-stroke-interaction-test
        PRIVATE cxx_std_20
    )
    target_include_directories(
        shadow-precision-direct-stroke-interaction-test
        PRIVATE src
    )
    target_link_libraries(
        shadow-precision-direct-stroke-interaction-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    qt_add_qml_module(
        shadow-precision-direct-stroke-interaction-test
        URI Shadow.DirectStrokeContract
        VERSION 1.0
        RESOURCE_PREFIX "/qt/qml"
        NO_PLUGIN
        QML_FILES
            qml/PrecisionActiveStrokeCoverage.qml
            qml/PrecisionCanvasZoomInput.qml
            qml/PrecisionCanvasPickerInput.qml
            qml/PrecisionRetouchSourcePreview.qml
            qml/PrecisionCropOverlay.qml
            qml/PrecisionLiquifyOverlay.qml
            qml/PrecisionLocalMaskOverlay.qml
            qml/ShadowIcon.qml
            qml/Theme.qml
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-direct-stroke-interaction-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-direct-stroke-interaction-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-direct-stroke-interaction
        COMMAND shadow-precision-direct-stroke-interaction-test
    )
    set_tests_properties(
        shadow-desktop-precision-direct-stroke-interaction
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(
        shadow-precision-point-color-section-contract-test
        tests/precision_point_color_section_contract_test.cpp
    )
    target_compile_features(
        shadow-precision-point-color-section-contract-test
        PRIVATE cxx_std_20
    )
    target_compile_definitions(
        shadow-precision-point-color-section-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_link_libraries(
        shadow-precision-point-color-section-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick
    )
    if(MSVC)
        target_compile_options(
            shadow-precision-point-color-section-contract-test
            PRIVATE /W4 /permissive-
        )
    else()
        target_compile_options(
            shadow-precision-point-color-section-contract-test
            PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion
        )
    endif()
    add_test(
        NAME shadow-desktop-precision-point-color-section-contract
        COMMAND shadow-precision-point-color-section-contract-test
    )
    set_tests_properties(
        shadow-desktop-precision-point-color-section-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

# Precision view transforms and asynchronous detail presentation own these
# focused contracts independently of the RAW/render implementation.
foreach(contract IN ITEMS viewport detail_surface zoom_input)
    add_executable(shadow-precision-${contract}-contract-test
        tests/precision_${contract}_contract_test.cpp)
    target_compile_features(shadow-precision-${contract}-contract-test PRIVATE cxx_std_20)
    target_compile_definitions(shadow-precision-${contract}-contract-test
        PRIVATE SHADOW_DESKTOP_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}")
    target_link_libraries(shadow-precision-${contract}-contract-test
        PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test)
    add_test(NAME shadow-desktop-precision-${contract}-contract
        COMMAND shadow-precision-${contract}-contract-test)
    set_tests_properties(shadow-desktop-precision-${contract}-contract
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endforeach()
target_include_directories(shadow-precision-detail_surface-contract-test PRIVATE src)
target_sources(shadow-precision-detail_surface-contract-test PRIVATE
    ${SHADOW_EDIT_PREVIEW_PROVIDER_TEST_SOURCES})

# Tool preferences and raw pointer delivery are independent of photo/render state.
foreach(contract IN ITEMS brush_presets stroke_input)
    add_executable(shadow-paint-${contract}-test
        tests/paint_${contract}_test.cpp
        src/paint_${contract}.cpp
        src/paint_${contract}.hpp)
    set_target_properties(shadow-paint-${contract}-test PROPERTIES AUTOMOC ON)
    target_compile_features(shadow-paint-${contract}-test PRIVATE cxx_std_20)
    target_include_directories(shadow-paint-${contract}-test PRIVATE src)
    target_link_libraries(shadow-paint-${contract}-test PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick)
    add_test(NAME shadow-desktop-paint-${contract} COMMAND shadow-paint-${contract}-test)
    set_tests_properties(shadow-desktop-paint-${contract}
        PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endforeach()

if(BUILD_TESTING)
    add_executable(shadow-tone-curve-editor-contract-test
        tests/tone_curve_editor_contract_test.cpp
        src/tone_curve_point_model.cpp src/tone_curve_point_model.hpp)
    target_compile_features(shadow-tone-curve-editor-contract-test PRIVATE cxx_std_20)
    target_include_directories(shadow-tone-curve-editor-contract-test PRIVATE src)
    target_link_libraries(shadow-tone-curve-editor-contract-test PRIVATE
        Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Test)
    qt_add_qml_module(shadow-tone-curve-editor-contract-test
        URI Shadow.CurveContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/ToneCurveEditor.qml qml/ShadowTabButton.qml
        qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/Theme.qml)
    qt_add_resources(shadow-tone-curve-editor-contract-test curve-test-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/eyedropper.svg icons/trash.svg icons/reset-all.svg)
    add_test(NAME shadow-desktop-tone-curve-editor-contract COMMAND shadow-tone-curve-editor-contract-test)
    set_tests_properties(shadow-desktop-tone-curve-editor-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30)
endif()

if(BUILD_TESTING)
    qt_add_executable(shadow-targeted-curve-contract-test tests/targeted_curve_contract_test.cpp)
    target_compile_features(shadow-targeted-curve-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-targeted-curve-contract-test PRIVATE Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    qt_add_qml_module(shadow-targeted-curve-contract-test
        URI Shadow.TargetedCurveContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/PrecisionTargetedCurveOverlay.qml qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/Theme.qml)
    qt_add_resources(shadow-targeted-curve-contract-test targeted-curve-test-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/close.svg icons/refresh.svg)
    add_test(NAME shadow-desktop-targeted-curve-contract COMMAND shadow-targeted-curve-contract-test)
    set_tests_properties(shadow-desktop-targeted-curve-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic" TIMEOUT 30 LABELS "desktop;grading")
endif()

if(BUILD_TESTING)
    qt_add_executable(shadow-paint-overlay-contract-test tests/paint_overlay_contract_test.cpp)
    target_compile_features(shadow-paint-overlay-contract-test PRIVATE cxx_std_20)
    target_include_directories(shadow-paint-overlay-contract-test PRIVATE src)
    target_link_libraries(shadow-paint-overlay-contract-test PRIVATE Qt6::Quick Qt6::Qml Qt6::Test)
    qt_add_qml_module(shadow-paint-overlay-contract-test
        URI Shadow.PaintContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        SOURCES src/paint_stroke_input.cpp src/paint_stroke_input.hpp
        QML_FILES qml/PrecisionPaintOverlay.qml)
    add_test(NAME shadow-desktop-paint-overlay-contract COMMAND shadow-paint-overlay-contract-test)
    set_tests_properties(shadow-desktop-paint-overlay-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30 LABELS "desktop;paint")
endif()

if(BUILD_TESTING)
    set_source_files_properties(
        tests/fixtures/grade_node_pane/PrecisionGradeNodeMenus.qml
        PROPERTIES QT_RESOURCE_ALIAS "qml/PrecisionGradeNodeMenus.qml")
    set_source_files_properties(
        tests/fixtures/grade_node_pane/PrecisionMaskCreateMenu.qml
        PROPERTIES QT_RESOURCE_ALIAS "qml/PrecisionMaskCreateMenu.qml")
    qt_add_executable(shadow-grade-node-pane-order-contract-test
        tests/precision_grade_node_pane_order_contract_test.cpp)
    target_compile_features(shadow-grade-node-pane-order-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-grade-node-pane-order-contract-test PRIVATE
        Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    qt_add_qml_module(shadow-grade-node-pane-order-contract-test
        URI Shadow.GradeNodePaneOrderContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/PrecisionGradeNodePane.qml qml/ShadowButton.qml
        qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/Theme.qml
        tests/fixtures/grade_node_pane/PrecisionGradeNodeMenus.qml
        tests/fixtures/grade_node_pane/PrecisionMaskCreateMenu.qml)
    qt_add_resources(shadow-grade-node-pane-order-contract-test grade-node-pane-test-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/grade-node-add.svg icons/grade-node.svg
        icons/overlay-show.svg icons/overlay-hide.svg icons/move-up.svg
        icons/move-down.svg icons/duplicate.svg icons/more-horizontal.svg icons/swap.svg icons/trash.svg)
    target_compile_definitions(shadow-grade-node-pane-order-contract-test PRIVATE
        SHADOW_COMPLETION_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-grade-node-pane-order-contract-test shadow-desktop-release-translations)
    add_test(NAME shadow-desktop-grade-node-pane-order-contract
        COMMAND shadow-grade-node-pane-order-contract-test)
    set_tests_properties(shadow-desktop-grade-node-pane-order-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic"
        TIMEOUT 30 LABELS "desktop;completion;grading")
endif()

if(BUILD_TESTING)
    qt_add_executable(shadow-precision-ai-completion-tools-contract-test
        tests/precision_ai_completion_tools_contract_test.cpp
        tests/precision_ai_completion_brush_contract.cpp)
    target_compile_features(shadow-precision-ai-completion-tools-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-precision-ai-completion-tools-contract-test PRIVATE
        Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    qt_add_qml_module(shadow-precision-ai-completion-tools-contract-test
        URI Shadow.CompletionContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/ShadowDialog.qml qml/PrecisionAiCompletionTools.qml
        qml/PrecisionAiCompletionOverlay.qml qml/ShadowButton.qml
        qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/ShadowSlider.qml
        qml/ShadowInlineSlider.qml qml/ShadowSwitch.qml qml/Theme.qml)
    qt_add_resources(shadow-precision-ai-completion-tools-contract-test completion-test-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/brush.svg icons/eraser.svg icons/undo.svg icons/clear.svg
        icons/close.svg icons/refresh.svg)
    target_compile_definitions(shadow-precision-ai-completion-tools-contract-test PRIVATE
        SHADOW_COMPLETION_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-precision-ai-completion-tools-contract-test shadow-desktop-release-translations)
    add_test(NAME shadow-desktop-precision-ai-completion-tools-contract
        COMMAND shadow-precision-ai-completion-tools-contract-test)
    set_tests_properties(shadow-desktop-precision-ai-completion-tools-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software;QT_QUICK_CONTROLS_STYLE=Basic"
        TIMEOUT 30 LABELS "desktop;completion")
endif()

    add_executable(shadow-auto-start-policy-test tests/auto_start_policy_test.cpp src/auto_start_policy.cpp)
    target_compile_features(shadow-auto-start-policy-test PRIVATE cxx_std_20)
    target_include_directories(shadow-auto-start-policy-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-auto-start-policy-test PRIVATE Qt6::Gui)
    add_test(NAME shadow-desktop-auto-start-policy COMMAND shadow-auto-start-policy-test)
    set_tests_properties(shadow-desktop-auto-start-policy PROPERTIES TIMEOUT 30 LABELS "desktop;grading")

    qt_add_executable(shadow-auto-start-panel-contract-test tests/auto_start_panel_contract_test.cpp)
    target_compile_features(shadow-auto-start-panel-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-auto-start-panel-contract-test PRIVATE Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    target_compile_definitions(shadow-auto-start-panel-contract-test PRIVATE
        SHADOW_AUTO_START_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-auto-start-panel-contract-test shadow-desktop-release-translations)
    qt_add_qml_module(shadow-auto-start-panel-contract-test
        URI Shadow.AutoStartContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/PrecisionAutoStart.qml qml/ShadowButton.qml qml/ShadowIconButton.qml
            qml/ShadowIcon.qml qml/ShadowSlider.qml qml/ShadowInlineSlider.qml
            qml/ShadowCheckBox.qml qml/ShadowSwitch.qml qml/Theme.qml)
    qt_add_resources(shadow-auto-start-panel-contract-test auto-start-icons PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons" FILES icons/close.svg icons/reset-all.svg icons/check.svg)
    add_test(NAME shadow-desktop-auto-start-panel COMMAND shadow-auto-start-panel-contract-test)
    set_tests_properties(shadow-desktop-auto-start-panel PROPERTIES TIMEOUT 30 LABELS "desktop;grading"
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic")

if(BUILD_TESTING)
    qt_add_executable(shadow-color-warper-interaction-test tests/color_warper_interaction_test.cpp)
    target_compile_features(shadow-color-warper-interaction-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-color-warper-interaction-test PRIVATE Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    target_compile_definitions(shadow-color-warper-interaction-test PRIVATE
        SHADOW_WARPER_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-color-warper-interaction-test shadow-desktop-release-translations)
    qt_add_qml_module(shadow-color-warper-interaction-test
        URI Shadow.WarperContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/ColorWarperEditor.qml qml/PrecisionColorWarperPanel.qml
            qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/ShadowSlider.qml
            qml/ShadowInlineSlider.qml qml/Theme.qml)
    qt_add_resources(shadow-color-warper-interaction-test warper-icons PREFIX "/icons"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons" FILES icons/reset-all.svg icons/close.svg)
    add_test(NAME shadow-desktop-color-warper-interaction COMMAND shadow-color-warper-interaction-test)
    set_tests_properties(shadow-desktop-color-warper-interaction PROPERTIES TIMEOUT 30 LABELS "desktop;grading"
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic")
endif()

    add_executable(shadow-edit-tool-protocol-test
        tests/edit_tool_protocol_test.cpp src/edit_tool_protocol.cpp src/edit_tool_protocol.hpp)
    target_compile_features(shadow-edit-tool-protocol-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-tool-protocol-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-edit-tool-protocol-test PRIVATE Qt6::Core)
    add_test(NAME shadow-desktop-edit-tool-protocol COMMAND shadow-edit-tool-protocol-test)

    add_executable(shadow-edit-tool-stdio-test tests/edit_tool_stdio_test.cpp
        src/edit_tool_stdio.cpp src/edit_tool_stdio.hpp src/edit_tool_protocol.cpp)
    target_compile_features(shadow-edit-tool-stdio-test PRIVATE cxx_std_20)
    target_include_directories(shadow-edit-tool-stdio-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(shadow-edit-tool-stdio-test PRIVATE Qt6::Core)
    add_test(NAME shadow-desktop-edit-tool-stdio COMMAND shadow-edit-tool-stdio-test)

    if(UNIX)
        find_package(Python3 COMPONENTS Interpreter REQUIRED)
        add_executable(shadow-edit-tool-fixture tests/edit_tool_fixture.cpp)
        target_compile_features(shadow-edit-tool-fixture PRIVATE cxx_std_20)
        target_link_libraries(shadow-edit-tool-fixture PRIVATE Qt6::Gui)
        add_test(NAME shadow-desktop-edit-tool-integration
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/tests/edit_tool_stdio_integration.py"
                    $<TARGET_FILE:shadow-desktop> $<TARGET_FILE:shadow-edit-tool-fixture>)
        set_tests_properties(shadow-desktop-edit-tool-integration PROPERTIES TIMEOUT 180 LABELS "desktop;editing;protocol")
        add_test(NAME shadow-desktop-edit-tool-owner-ui
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/tests/edit_tool_owner_ui_test.py"
                    $<TARGET_FILE:shadow-desktop> $<TARGET_FILE:shadow-edit-tool-fixture>)
        set_tests_properties(shadow-desktop-edit-tool-owner-ui PROPERTIES TIMEOUT 150 LABELS "desktop;editing;ui")
    endif()

if(BUILD_TESTING)
    qt_add_executable(shadow-subject-emphasis-panel-contract-test
        tests/subject_emphasis_panel_contract_test.cpp)
    target_compile_features(shadow-subject-emphasis-panel-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-subject-emphasis-panel-contract-test PRIVATE
        Qt6::Gui Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    target_compile_definitions(shadow-subject-emphasis-panel-contract-test PRIVATE
        SHADOW_SUBJECT_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-subject-emphasis-panel-contract-test shadow-desktop-release-translations)
    qt_add_qml_module(shadow-subject-emphasis-panel-contract-test
        URI Shadow.SubjectEmphasisContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/PrecisionSubjectEmphasisHeader.qml qml/ShadowButton.qml qml/Theme.qml)
    add_test(NAME shadow-desktop-subject-emphasis-panel-contract
        COMMAND shadow-subject-emphasis-panel-contract-test)
    set_tests_properties(shadow-desktop-subject-emphasis-panel-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic"
        TIMEOUT 30 LABELS "desktop;grading")

    qt_add_executable(shadow-adjustment-transfer-panel-contract-test
        tests/adjustment_transfer_panel_contract_test.cpp)
    target_compile_features(shadow-adjustment-transfer-panel-contract-test PRIVATE cxx_std_20)
    target_link_libraries(shadow-adjustment-transfer-panel-contract-test PRIVATE
        Qt6::Gui Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
    target_compile_definitions(shadow-adjustment-transfer-panel-contract-test PRIVATE
        SHADOW_TRANSFER_TRANSLATION="${CMAKE_CURRENT_BINARY_DIR}/shadow_zh_CN.qm")
    add_dependencies(shadow-adjustment-transfer-panel-contract-test shadow-desktop-release-translations)
    qt_add_qml_module(shadow-adjustment-transfer-panel-contract-test
        URI Shadow.AdjustmentTransferContract VERSION 1.0 RESOURCE_PREFIX "/qt/qml" NO_PLUGIN
        QML_FILES qml/AdjustmentTransferDialog.qml qml/ShadowDialog.qml qml/ShadowButton.qml
            qml/ShadowCheckBox.qml qml/ShadowIconButton.qml qml/ShadowIcon.qml qml/Theme.qml)
    qt_add_resources(shadow-adjustment-transfer-panel-contract-test transfer-panel-icons
        PREFIX "/icons" BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
        FILES icons/check.svg icons/chevron-down.svg)
    add_test(NAME shadow-desktop-adjustment-transfer-panel-contract
        COMMAND shadow-adjustment-transfer-panel-contract-test)
    set_tests_properties(shadow-desktop-adjustment-transfer-panel-contract PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_CONTROLS_STYLE=Basic"
        TIMEOUT 30 LABELS "desktop;grading")
endif()
