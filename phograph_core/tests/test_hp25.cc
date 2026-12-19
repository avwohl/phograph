// Drive the example through its actual Phograph entry points and key codes.
#include "pho_eval.h"
#include "pho_prim.h"
#include "pho_serial.h"
#include <cmath>
#include <fstream>
#include <iostream>
#include <sstream>
#include <stdexcept>

using namespace pho;

struct Calculator {
    Project project;
    Evaluator engine;
    std::string display, status, trace;
    int delay = 0;
    int checks = 0;

    explicit Calculator(const char* path) {
        register_all_prims();
        std::ifstream file(path);
        std::stringstream data;
        data << file.rdbuf();
        std::string error;
        if (!load_project_from_json(data.str(), project, error)) throw std::runtime_error(error);
        reset();
    }

    void check(bool pass, const std::string& message) {
        if (!pass) throw std::runtime_error(trace + " -> " + display + " (" + status + "): " + message);
        ++checks;
    }

    void send(const std::string& key) {
        trace += " " + key;
        auto result = key == "main" ? engine.call_method(project, "main", {})
                                    : engine.call_method(project, "key", {Value::string(key)});
        auto& out = result.outputs;
        if (result.status != EvalStatus::Success || out.size() != 5 ||
            !out[0].is_string() || !out[1].is_string() || !out[4].is_integer())
            throw std::runtime_error(trace + " failed: " + result.err_val.to_display_string());
        display = out[0].as_string()->str();
        status = out[1].as_string()->str();
        delay = static_cast<int>(out[4].as_integer());
    }

    void reset() {
        trace.clear();
        send("main");
    }

    void keys(const std::string& codes) {
        std::istringstream input(codes);
        for (std::string token; input >> token;) send(token);
    }

    void expect(const std::string& codes, const std::string& answer) {
        keys(codes);
        check(display == answer, "expected " + answer);
    }

    void example(const std::string& codes, const std::string& answer) {
        reset();
        expect(codes, answer);
    }

    double number(const std::string& field) {
        return engine.persistent_store.at("machine").as_dict()->get(Value::string(field)).as_number();
    }

    void finish(const std::string& answer) {
        for (int i = 0; i < 500 && delay; ++i) send("tick");
        check(!delay, "program did not stop");
        expect("", answer);
    }

    void math() {
        // Entry, stack lift, roll, exchange, LAST x, and percentage.
        example("01 31 02 31 03 31 04 22", "3.00");
        check(number("y") == 2 && number("z") == 1 && number("t") == 4, "roll");
        expect("21", "2.00");
        expect("41", "1.00");
        expect("14 73", "2.00");
        expect("14 34", "0.00");
        check(number("t") == 0 && number("z") == 0 && number("y") == 0, "clear stack");
        example("01 05 00 00 31 06 73 05 15 21", "97.50");
        expect("51", "1597.50");
        example("01 02 73 03 32 14 01", "-12.00");
        example("01 02 73 03 32 15 01", "-0.30");
        expect("15 03", "0.30");
        example("04 15 22", "0.25");
        example("01 04 08 73 08 04 14 02", "12.20");
        expect("15 02", "148.84");
        example("02 31 08 14 03", "256.00");
        example("01 15 07", "2.72");
        expect("14 07", "1.00");
        example("03 15 08", "1000.00");
        expect("14 08", "3.00");

        // Memory arithmetic leaves the original number in X.
        for (int i = 0; i < 8; ++i) {
            const std::string reg = "0" + std::to_string(i);
            example("09 23 " + reg + " 03 23 51 " + reg, "3.00");
            expect("24 " + reg, "12.00");
            expect("02 23 41 " + reg + " 23 61 " + reg + " 04 23 71 " + reg + " 24 " + reg, "5.00");
            expect("14 33 24 " + reg, "0.00");
        }
        example("05 31 03 23 14 31 51", "8.00");

        // Statistics use R3 through R7. Each pair enters y first.
        example("07 31 05 25 05 31 03 25 09 31 08 25", "3.00");
        check(number("04") == 21 && number("05") == 122 &&
              number("06") == 98 && number("07") == 16 && number("last") == 8, "summations");
        expect("14 21", "5.33");
        expect("14 22", "2.52");
        expect("09 31 08 14 25", "2.00");
        expect("14 21", "4.00");
        expect("14 22", "1.41");

        // Angle modes, inverse functions, polar coordinates, and time.
        example("03 00 14 04", "0.50");
        expect("15 04", "30.00");
        example("06 00 14 05", "0.50");
        expect("15 05", "60.00");
        example("04 05 14 06", "1.00");
        expect("15 06", "45.00");
        example("15 33 15 73 02 71 14 04", "1.00");
        expect("15 04", "1.57");
        expect("15 34 01 15 04", "100.00");
        expect("15 32 01 15 04", "90.00");
        example("03 31 04 15 09", "5.00");
        check(std::abs(number("y") - 36.86989764584402) < 1e-12, "polar angle");
        expect("14 09", "4.00");
        check(std::abs(number("y") - 3) < 1e-12, "rectangular Y");
        example("14 11 04 01 02 73 05 06 14 00", "12.3336");
        expect("15 00", "12.5600");
        example("01 03 07 73 04 05 01 02 15 00 14 11 04", "137.7533");
    }

    void display_modes() {
        example("01 02 03 73 04 05 06 07 31", "123.46");
        expect("14 12 02", "1.23 02");
        expect("14 12 07", "1.2345670 02");
        expect("14 11 00", "123.");
        example("73 00 00 00 00 01 02 03 04 05 14 13 00", "12.3 -06");
        expect("14 13 02", "12.345 -06");
        expect("14 13 05", "12.345000 -06");
        expect("14 13 09", "12.345000 -06");
        expect("14 13 00 01 00 61", "123. -06");
        expect("01 00 61", "1.23 -03");
        example("06 73 06 02 05 33 32 02 07", "6.625 -27");
        expect("31 05 00 61", "3.3125000 -25");
        example("73 00 05 31 03 14 03", "1.2500000 -04");
        example("01 05 08 02 00 00 00 31 01 08 04 02 61", "2914044000.");
        expect("01 00 61", "2.9140440 10");
        example("01 73 00 00 00 00 00 00 00 09 04 14 12 07", "1.0000001 00");
        expect("14 12 08", "1.0000000 00");
        example("01 73 02 03 04 05 06 07 08 09 01 02 03 04 05 06 31", "1.23");
        check(number("x") == 1.23456789123456, "long entry");
        expect("14 11 09", "1.234567891");
        example("33 04 09 31 33 05 00 61", "1.0000000 99");
        expect("01 00 00 61", "9.9999999 99");
        example("33 32 09 09 31 01 00 71", "0.00");
        example("33 05 00 23 00 07 73 05 33 05 00 23 61 00", "OF");
        expect("34", "0.00");
        example("01 32 15 03", "1.00");
        example("01 73 00 00 05 31", "1.01");
        example("01 02 03 04 05 06 07 08 09 33", "123456789.");
        example("01 02 03 04 05 06 07 08 09 00 01 73 05", "1234567890.");
        check(number("x") == 12345678901.5, "the input can exceed the display width");
        expect("31", "1.2345679 10");
    }

    void errors() {
        for (const char* bad : {"01 31 00 71", "00 31 02 14 03", "02 32 14 02", "00 15 22",
                                "00 14 08", "01 32 14 07", "02 15 04", "02 15 05",
                                "00 23 71 03", "14 21", "01 25 14 22"}) {
            example(bad, "Error");
            expect("34", "0.00");
        }
        example("00 15 22 05", "5.");
        example("switch1 15 22 14 21 switch1 14 32 74", "0.00");
        finish("Error");
        expect("switch1", "01   15 22");
    }

    void program() {
        example("switch1 14 32", "00");
        expect("11", "01   13 00");
        expect("12 12", "00");
        expect("14 11 04", "01   14 11 04");
        expect("23 51 01", "02   23 51 01");
        expect("13 00 01", "03   13 01");
        expect("12 15 74", "03   15 74");
        expect("14 32 11", "01   13 00");

        // Review a step on press. SST executes it on release. BST only moves back.
        example("switch1 15 02 15 73 61 switch1 13 00 00 01 00 hold11", "01   15 02");
        expect("11 release", "100.00");
        expect("hold11", "02   15 73");
        expect("11 release", "3.14");
        expect("11", "314.16");
        expect("hold12", "03   61");
        expect("12 release", "314.16");
        expect("switch1", "03   61");
        expect("switch1 13 00 02 switch1", "02   15 73");

        // Repeat the two programs in the example guide.
        reset();
        keys("switch1 14 32 15 02 15 73 61 switch1 14 32 01 00 74");
        finish("314.16");
        keys("02 74");
        finish("12.57");
        reset();
        keys("switch1 14 32 14 74 01 41 15 61 13 00 01 switch1 14 32 03 31 74");
        for (int i = 3; i > 0; --i) {
            send("tick");
            check(delay == 1000 && number("x") == i, "countdown");
            keys("tick tick tick tick");
        }
        finish("0.00");

        // Stop to read the base area, then resume to find the cylinder volume.
        example("switch1 15 02 15 73 61 74 61 switch1 14 32 02 05 31 01 00 74", "10.");
        finish("314.16");
        check(number("pc") == 5, "resume address");
        keys("74");
        finish("7853.98");
        check(number("pc") == 0, "GTO 00");
        // Square successive integers, pause for one second and branch back.
        reset();
        keys("switch1 00 23 01 24 01 15 02 14 74 01 23 51 01 13 00 03 switch1 14 32 74");
        expect("tick tick tick tick tick", "0.00");
        check(delay == 1000 && number("pc") == 6, "PAUSE");
        expect("tick tick tick tick tick tick", "1.00");
        check(delay == 1000 && number("01") == 1, "loop");
        expect("09", "1.00");
        check(!delay, "any key stops execution");
        // X is less than Y here, but greater than zero.
        reset();
        keys("switch1 14 41 15 02 switch1 14 32 03 31 02 74");
        finish("4.00");
        reset();
        keys("switch1 15 41 15 02 switch1 14 32 03 31 02 74");
        finish("2.00");

        // Test each true and false path. A false condition skips the square.
        for (const auto& shift : {"14", "15"}) {
            for (const std::string compare : {"41", "51", "61", "71"}) {
                for (int x : {-2, 0, 2}) {
                    reset();
                    keys(std::string("switch1 ") + shift + " " + compare + " 15 02 switch1 14 32");
                    keys(x == -2 ? "02 32" : x ? "02" : "00");
                    keys("74 tick");
                    const bool pass = compare == "41" ? x < 0 : compare == "51" ? x >= 0 :
                                      compare == "61" ? x != 0 : x == 0;
                    check(number("pc") == (pass ? 2 : 3), "conditional skip");
                    finish(pass && x ? "4.00" : x == -2 ? "-2.00" : x ? "2.00" : "0.00");
                }
            }
        }
        reset();
        send("switch1");
        for (int i = 1; i <= 48; ++i) keys("15 74");
        expect("15 02", "49   15 02");
        expect("switch1 13 04 09 03 74", "3.");
        finish("9.00");
        check(number("pc") == 0, "end of program memory");
        expect("switch0", "");
        expect("07 31 switch0", "0.00");
        expect("switch1 11", "01   13 00");
    }

    void test() {
        display_modes();
        errors();
        program();
        math();
        reset();
        expect("", "0.00");
        example("03 31 04 51 02 61", "14.00");
        example("02 31 03 51", "5.00");
        example("01 31 03 71", "0.33");
        check(number("x") == 1.0 / 3, "the display must not round X");
        expect("23 00 34 24 00 03 61", "1.00");
        check(number("00") == 1.0 / 3, "register precision");
        example("15 73", "3.14");
        check(number("x") == std::acos(-1.0), "pi precision");
        example("switch1 15 02", "01   15 02");
        expect("15 73 61", "03   61");
        expect("switch1 14 32 01 00 74", "10.");
        finish("314.16");
    }
};

int main(int argc, char** argv) {
    if (argc != 2) return 2;
    try {
        Calculator calc(argv[1]);
        calc.test();
        std::cout << calc.checks << " HP-25 checks passed\n";
    } catch (const std::exception& e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
