#include <iostream>
#include <string>
#include <vector>
#include <nlohmann/json.hpp>

using json = nlohmann::json;

static const char B64_CHARS[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

std::string base64_encode(const std::string& input) {
    std::string output;
    int val = 0, valb = -6;
    for (unsigned char c : input) {
        val = (val << 8) + c;
        valb += 8;
        while (valb >= 0) {
            output.push_back(B64_CHARS[(val >> valb) & 0x3F]);
            valb -= 6;
        }
    }
    if (valb > -6) {
        output.push_back(B64_CHARS[((val << 8) >> (valb + 8)) & 0x3F]);
    }
    while (output.size() % 4) {
        output.push_back('=');
    }
    return output;
}

std::string base64_decode(const std::string& input, bool& success) {
    static const int B64_INDEX[256] = {
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,62,-1,-1,-1,63,
        52,53,54,55,56,57,58,59,60,61,-1,-1,-1,-1,-1,-1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,10,11,12,13,14,
        15,16,17,18,19,20,21,22,23,24,25,-1,-1,-1,-1,-1,
        -1,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,
        41,42,43,44,45,46,47,48,49,50,51,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
    };

    // Strip whitespace
    std::string cleaned;
    for (char c : input) {
        if (c != ' ' && c != '\n' && c != '\r' && c != '\t') {
            cleaned.push_back(c);
        }
    }

    // Validate
    for (size_t i = 0; i < cleaned.size(); i++) {
        char c = cleaned[i];
        if (c == '=') {
            // Padding should only appear at the end
            for (size_t j = i; j < cleaned.size(); j++) {
                if (cleaned[j] != '=') {
                    success = false;
                    return "";
                }
            }
            break;
        }
        if (B64_INDEX[(unsigned char)c] == -1) {
            success = false;
            return "";
        }
    }

    if (cleaned.size() % 4 != 0) {
        success = false;
        return "";
    }

    std::string output;
    int val = 0, valb = -8;
    for (char c : cleaned) {
        if (c == '=') break;
        val = (val << 6) + B64_INDEX[(unsigned char)c];
        valb += 6;
        if (valb >= 0) {
            output.push_back(char((val >> valb) & 0xFF));
            valb -= 8;
        }
    }

    success = true;
    return output;
}

json handle_info() {
    return {
        {"name", "base64-tool"},
        {"description", "Encode text to Base64 or decode Base64 to text"},
        {"version", "1.0.0"},
        {"parameters_schema", {
            {"type", "object"},
            {"properties", {
                {"action", {
                    {"type", "string"},
                    {"enum", {"encode", "decode"}},
                    {"description", "encode: text to Base64. decode: Base64 to text"}
                }},
                {"input", {
                    {"type", "string"},
                    {"description", "The text to encode or the Base64 string to decode"}
                }}
            }},
            {"required", {"action", "input"}}
        }}
    };
}

json handle_execute(const json& params) {
    std::string action = params.value("action", "");
    std::string input = params.value("input", "");

    if (input.empty()) {
        return {
            {"output", "Error: input parameter is required"},
            {"success", false},
            {"metadata", nullptr}
        };
    }

    if (action == "encode") {
        std::string encoded = base64_encode(input);
        return {
            {"output", encoded},
            {"success", true},
            {"metadata", {
                {"action", "encode"},
                {"input_length", (int)input.size()},
                {"output_length", (int)encoded.size()}
            }}
        };
    }

    if (action == "decode") {
        bool ok = false;
        std::string decoded = base64_decode(input, ok);
        if (!ok) {
            return {
                {"output", "Error: invalid Base64 input"},
                {"success", false},
                {"metadata", {{"action", "decode"}}}
            };
        }
        return {
            {"output", decoded},
            {"success", true},
            {"metadata", {
                {"action", "decode"},
                {"input_length", (int)input.size()},
                {"output_length", (int)decoded.size()}
            }}
        };
    }

    return {
        {"output", "Error: unknown action '" + action + "'"},
        {"success", false},
        {"metadata", nullptr}
    };
}

int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        // Trim whitespace
        while (!line.empty() && (line.back() == '\r' || line.back() == '\n' || line.back() == ' ')) {
            line.pop_back();
        }
        if (line.empty()) continue;

        json req;
        try {
            req = json::parse(line);
        } catch (...) {
            continue;
        }

        std::string method = req.value("method", "");
        auto id = req["id"];

        json resp;
        resp["jsonrpc"] = "2.0";
        resp["id"] = id;

        if (method == "info") {
            resp["result"] = handle_info();
        } else if (method == "execute") {
            json params = req.value("params", json::object());
            resp["result"] = handle_execute(params);
        } else if (method == "shutdown") {
            resp["result"] = nullptr;
            std::cout << resp.dump() << std::endl;
            return 0;
        } else {
            resp["error"] = {{"code", -32601}, {"message", "Method not found"}};
        }

        std::cout << resp.dump() << std::endl;
    }

    return 0;
}
