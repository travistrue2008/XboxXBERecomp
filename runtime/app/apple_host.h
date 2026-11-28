#pragma once
// Apple (macOS, later tvOS) stand-ins for what the Linux build reads from /proc: this process's
// own executable and its argument vector. Darwin has no /proc; dyld and the C runtime hold both.
// Included only under __APPLE__, so the Windows and Linux builds never see it.
#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <crt_externs.h>    // _NSGetArgc, _NSGetArgv
#include <mach-o/dyld.h>    // _NSGetExecutablePath
#include <sys/sysctl.h>

#include <climits>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <string>
#include <vector>

namespace apple {

// The running executable, symlinks resolved (what readlink("/proc/self/exe") gives on Linux).
// Inside an .app this is <bundle>/Contents/MacOS/<name>. Empty if dyld cannot say.
inline std::string ExePath() {
    uint32_t size = 0;
    _NSGetExecutablePath(nullptr, &size);
    std::string raw(size, '\0');
    if (_NSGetExecutablePath(raw.data(), &size) != 0) return {};
    raw.resize(std::char_traits<char>::length(raw.c_str()));
    char resolved[PATH_MAX];
    return realpath(raw.c_str(), resolved) ? std::string(resolved) : raw;
}

// The process's argv (the counterpart of /proc/self/cmdline split at its NULs).
inline std::vector<std::string> Args() {
    std::vector<std::string> out;
    int argc = *_NSGetArgc();
    char** argv = *_NSGetArgv();
    for (int i = 0; i < argc; i++)
        if (argv[i]) out.emplace_back(argv[i]);
    return out;
}

// A sysctl string such as "machdep.cpu.brand_string" or "kern.osproductversion"; empty if absent.
inline std::string Sysctl(const char* name) {
    size_t size = 0;
    if (sysctlbyname(name, nullptr, &size, nullptr, 0) != 0 || !size) return {};
    std::string s(size, '\0');
    if (sysctlbyname(name, s.data(), &size, nullptr, 0) != 0) return {};
    s.resize(std::char_traits<char>::length(s.c_str()));
    return s;
}

// Where the runtime writes (settings, logs, the hard disk, shader cache, captures). Inside an .app bundle
// (the executable in <bundle>/Contents/MacOS) the bundle is signed and may be read-only, so writes go to
// ~/Library/Application Support/<name> - the app's container under the sandbox, since HOME points there.
// A bare executable (a build tree) keeps writing beside itself, as on Linux.
//
// tvOS: the app's own container (HOME), in Library/Caches. tvOS gives an app no other local storage it can
// count on, and may empty Caches when space runs low - logs and the shader cache can be rebuilt, saves (the
// hard disk) are the open question of docs/apple-port-plan.md phase 4.
inline std::filesystem::path DataDir(const std::filesystem::path& exe_dir, const wchar_t* name) {
    namespace fs = std::filesystem;
#if TARGET_OS_TV
    const char* where = "Caches";
#else
    if (exe_dir.filename() != "MacOS" || exe_dir.parent_path().filename() != "Contents") return exe_dir;
    const char* where = "Application Support";
#endif
    const char* home = std::getenv("HOME");
    if (!home || !*home) return exe_dir;
    std::string n;
    for (const wchar_t* c = name; c && *c; c++) n += char(*c < 0x80 ? *c : '_');
    fs::path dir = fs::path(home) / "Library" / where / (n.empty() ? std::string("XbeRecomp") : n);
    std::error_code ec;
    fs::create_directories(dir, ec);
    return ec ? exe_dir : dir;
}

}  // namespace apple
#endif  // __APPLE__
