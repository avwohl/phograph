// Run a Phograph example and report its outputs, console text, and frames.

#include "pho_value.h"
#include "pho_graph.h"
#include "pho_eval.h"
#include "pho_prim.h"
#include "pho_serial.h"
#include <fstream>
#include <sstream>
#include <iostream>
#include <string>
#include <vector>

// Console capture
static std::string g_console;
static std::vector<uint8_t> g_frame;
static int32_t g_width = 0, g_height = 0;
static size_t g_frames = 0;
namespace pho {
void pho_console_write(const std::string& text) {
    g_console += text;
}
void pho_display_blit(const uint8_t* data, int32_t w, int32_t h) {
    if (data && w > 0 && h > 0) {
        g_frame.assign(data, data + static_cast<size_t>(w) * h * 4);
        g_width = w;
        g_height = h;
        ++g_frames;
    }
}
}

// Keep the real tone generator. Replace only the audio device.
static void use_silent_audio() {
    using namespace pho;
    auto& registry = PrimitiveRegistry::instance();
    static bool started = false;
    registry.register_prim("sound-init", 2, 1, [](const std::vector<Value>& in) {
        started = in[0].is_integer() && in[0].as_integer() == 22050 &&
                  in[1].is_boolean() && !in[1].as_boolean();
        return PrimResult::success(Value::boolean(started));
    });
    registry.register_prim("sound-play", 1, 1, [](const std::vector<Value>& in) {
        if (!started || !in[0].is_data()) return PrimResult::fail();
        return PrimResult::success(Value::integer(in[0].as_data()->length()));
    });
}

int main(int argc, char** argv) {
    if (argc < 2) {
        std::cerr << "Usage: test_harness <file.json> [--frame path] [--http-body text] [--silent]\n";
        return 1;
    }

    if (argc == 2 && std::string(argv[1]) == "--registry") {
        pho::register_all_prims();
        const auto& registry = pho::PrimitiveRegistry::instance();
        for (const auto& name : registry.names()) {
            const auto* prim = registry.find(name);
            std::cout << name << '\t' << prim->num_inputs << '\t' << prim->num_outputs << '\n';
        }
        return 0;
    }

    // Read JSON file
    std::ifstream ifs(argv[1]);
    if (!ifs) {
        std::cout << "ERROR: cannot open " << argv[1] << "\n";
        std::cout << "FAIL\n";
        return 1;
    }
    std::stringstream ss;
    ss << ifs.rdbuf();
    std::string json = ss.str();

    // Register all primitives
    pho::register_all_prims();
    // Keep the tests offline even when the host has a network connection.
    pho::PrimitiveRegistry::instance().register_prim("http-get", 1, 1, [](const std::vector<pho::Value>&) {
        return pho::PrimResult::fail_with(pho::Value::error("http-get: request failed"));
    });
    std::string frame_path;
    for (int i = 2; i < argc; ++i) {
        std::string option = argv[i];
        if (option == "--frame" && i + 1 < argc) {
            frame_path = argv[++i];
        } else if (option == "--silent") {
            use_silent_audio();
        } else if (option == "--http-body" && i + 1 < argc) {
            using namespace pho;
            std::string body = argv[++i];
            PrimitiveRegistry::instance().register_prim("http-get", 1, 1, [body](const std::vector<Value>& in) {
                if (!in[0].is_string() || in[0].as_string()->str() != "https://example.com/")
                    return PrimResult::fail();
                return PrimResult::success(Value::string(body));
            });
        } else {
            std::cerr << "Invalid option or missing argument: " << option << "\n";
            return 1;
        }
    }

    // Load project
    pho::Project project;
    std::string load_error;
    if (!pho::load_project_from_json(json, project, load_error)) {
        std::cout << "LOAD ERROR: " << load_error << "\n";
        std::cout << "FAIL\n";
        return 1;
    }

    const auto* entry = project.entry_method();
    if (!entry) {
        std::cout << "NO MAIN METHOD\n";
        std::cout << "FAIL\n";
        return 1;
    }

    // Run
    g_console.clear();
    pho::Evaluator eval;
    eval.max_steps = 50000;
    auto result = eval.call_method(project, entry->name, {});

    // Report
    switch (result.status) {
        case pho::EvalStatus::Success:
            std::cout << "STATUS: success\n";
            break;
        case pho::EvalStatus::Failure:
            std::cout << "STATUS: failure\n";
            break;
        case pho::EvalStatus::Error:
            std::cout << "STATUS: error\n";
            if (!result.err_val.is_null()) {
                std::cout << "ERROR: " << result.err_val.to_display_string() << "\n";
            }
            break;
    }

    if (!result.outputs.empty()) {
        std::cout << "OUTPUTS:";
        for (size_t i = 0; i < result.outputs.size(); i++) {
            std::cout << " " << result.outputs[i].to_display_string();
        }
        std::cout << "\n";
    }

    if (!g_console.empty()) {
        std::cout << "CONSOLE: " << g_console;
        if (g_console.back() != '\n') std::cout << "\n";
    }

    if (g_frames) {
        std::cout << "CANVAS: " << g_width << "x" << g_height << " frames=" << g_frames << "\n";
        if (!frame_path.empty()) {
            std::ofstream out(frame_path, std::ios::binary);
            if (!out.write(reinterpret_cast<const char*>(g_frame.data()), g_frame.size())) {
                std::cerr << "Cannot write frame to " << frame_path << "\n";
                return 1;
            }
        }
    }

    if (result.status == pho::EvalStatus::Success) {
        std::cout << "PASS\n";
        return 0;
    } else {
        std::cout << "FAIL\n";
        return 1;
    }
}
