#pragma once
#ifdef _WIN32
#include <windows.h>
#include <string>

namespace pho {

// ---- UTF-8 / UTF-16 conversion -------------------------------------------

inline std::wstring utf8_to_utf16(const char* utf8, int utf8_len = -1) {
    if (!utf8 || (utf8_len == 0)) return std::wstring();
    int needed = MultiByteToWideChar(CP_UTF8, 0, utf8, utf8_len, nullptr, 0);
    if (needed <= 0) return std::wstring();
    std::wstring result(static_cast<size_t>(needed), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, utf8, utf8_len, &result[0], needed);
    // If utf8_len was -1, the result includes a NUL terminator in the count.
    if (utf8_len == -1 && !result.empty() && result.back() == L'\0')
        result.pop_back();
    return result;
}

inline std::string utf16_to_utf8(const wchar_t* utf16, int utf16_len = -1) {
    if (!utf16 || (utf16_len == 0)) return std::string();
    int needed = WideCharToMultiByte(CP_UTF8, 0, utf16, utf16_len, nullptr, 0, nullptr, nullptr);
    if (needed <= 0) return std::string();
    std::string result(static_cast<size_t>(needed), '\0');
    WideCharToMultiByte(CP_UTF8, 0, utf16, utf16_len, &result[0], needed, nullptr, nullptr);
    if (utf16_len == -1 && !result.empty() && result.back() == '\0')
        result.pop_back();
    return result;
}

} // namespace pho
#endif
