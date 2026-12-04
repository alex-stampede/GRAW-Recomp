# Build the Metal plugin from the local renderer reference against GRAW's SDK.
# Keep the Xenos shader translator and shared-memory implementation paired with
# the runtime, including the GRAW fixes applied to that SDK checkout.
# The SDK has already defined its targets. This local setting only prevents
# rexglue_configure_target from staging Vulkan loader files beside GRAW.
set(REXGLUE_USE_VULKAN OFF)
set(GRAW_METAL_SOURCE "" CACHE PATH "Local GRFS-Native-Metal renderer source")
set(GRAW_METAL_DEPENDENCIES "" CACHE PATH "XeniOS checkout supplying metal-cpp and SPIRV-Cross")
# Stage on every host build so edits confined to the runtime-loaded plugin
# are picked up even when the executable itself does not need to relink.
function(graw_stage_metal target)
    if(TARGET rexgpu-metal)
        set(plugin rexgpu-metal)
    elseif(TARGET rex::gpu-metal)
        set(plugin rex::gpu-metal)
    else()
        message(STATUS "${target}: stage a matching librexgpu-metal.dylib beside the executable before running")
        return()
    endif()
    add_custom_target(${target}_metal
        COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_FILE_DIR:${target}>"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "$<TARGET_FILE:${plugin}>" "$<TARGET_FILE_DIR:${target}>"
        DEPENDS "$<TARGET_FILE:${plugin}>"
        VERBATIM)
    add_dependencies(${target} ${target}_metal)
endfunction()

if(NOT GRAW_METAL_SOURCE)
    return()
endif()
if(NOT TARGET rexgpu-xenos)
    message(FATAL_ERROR "GRAW Metal requires an in-tree SDK (set REXSDK_DIR)")
endif()

set(cross "${GRAW_METAL_DEPENDENCIES}/third_party/SPIRV-Cross")
foreach(required
        "${GRAW_METAL_SOURCE}/compat.h"
        "${GRAW_METAL_SOURCE}/src/plugin_main.cpp"
        "${GRAW_METAL_SOURCE}/generated/xenia/ui/shaders/bytecode/metal/immediate_vs.h"
        "${cross}/spirv_msl.cpp"
        "${GRAW_METAL_DEPENDENCIES}/third_party/metal-cpp/Metal/Metal.hpp")
    if(NOT EXISTS "${required}")
        message(FATAL_ERROR "Missing Metal build input: ${required}")
    endif()
endforeach()

get_target_property(xenos_dir rexgpu-xenos SOURCE_DIR)
get_target_property(xenos_sources rexgpu-xenos SOURCES)
list(FILTER xenos_sources EXCLUDE REGEX "^(plugin_main[.]cpp|pipeline/shader/spirv_translator_rb[.]cpp)$|^(vulkan|d3d12)/")
list(TRANSFORM xenos_sources PREPEND "${xenos_dir}/")
file(GLOB metal_sources CONFIGURE_DEPENDS
    "${GRAW_METAL_SOURCE}/src/*.cpp"
    "${GRAW_METAL_SOURCE}/src/rex/graphics/metal/*.cc"
    "${GRAW_METAL_SOURCE}/src/rex/graphics/pipeline/shader/spirv_translator_rb.cpp"
    "${GRAW_METAL_SOURCE}/src/rex/ui/metal/*.cc"
    "${GRAW_METAL_SOURCE}/src/rex/ui/metal/*.mm")

add_library(rexgpu-metal SHARED
    ${xenos_sources}
    ${metal_sources}
    "${cross}/spirv_cross.cpp"
    "${cross}/spirv_parser.cpp"
    "${cross}/spirv_cross_parsed_ir.cpp"
    "${cross}/spirv_cfg.cpp"
    "${cross}/spirv_glsl.cpp"
    "${cross}/spirv_msl.cpp")
set_target_properties(rexgpu-metal PROPERTIES
    OBJCXX_STANDARD 23 OBJCXX_STANDARD_REQUIRED ON
    CXX_VISIBILITY_PRESET hidden OBJCXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    DEBUG_POSTFIX d RELWITHDEBINFO_POSTFIX rd
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/plugins"
    INSTALL_NAME_DIR "@rpath"
    BUILD_WITH_INSTALL_RPATH ON INSTALL_RPATH "@loader_path")
target_include_directories(rexgpu-metal BEFORE PRIVATE
    "${GRAW_METAL_SOURCE}/src"
    "${GRAW_METAL_SOURCE}/generated"
    "${GRAW_METAL_DEPENDENCIES}"
    "${GRAW_METAL_DEPENDENCIES}/src"
    "${GRAW_METAL_DEPENDENCIES}/third_party/metal-cpp"
    "${cross}"
    "${REXSDK_DIR}/thirdparty/renderdoc")
foreach(source IN LISTS metal_sources)
    set_property(SOURCE "${source}" APPEND PROPERTY COMPILE_OPTIONS
        -include "${GRAW_METAL_SOURCE}/compat.h")
endforeach()
target_compile_options(rexgpu-metal PRIVATE -fblocks)
target_link_libraries(rexgpu-metal PRIVATE rex::runtime xxHash::xxhash
    glslang::SPIRV glslang MachineIndependent GenericCodeGen OSDependent OGLCompiler
    "-framework Metal" "-framework MetalFX" "-framework QuartzCore" "-framework Foundation")
