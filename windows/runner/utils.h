#ifndef RUNNER_UTILS_H_
#define RUNNER_UTILS_H_

#include <string>
#include <vector>

void CreateAndAttachConsole();

// Returns an empty string on conversion failure.
std::string Utf8FromUtf16(const wchar_t* utf16_string);

// UTF-8 arguments exclude the executable name.
std::vector<std::string> GetCommandLineArguments();

#endif  // RUNNER_UTILS_H_
