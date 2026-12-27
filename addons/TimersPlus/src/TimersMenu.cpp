// _TimersMenu.dll - for TimersPlus: tells Lua which spell the game's magic menu cursor is on.
// The game keeps that spell's number at a fixed place in FFXiMain.dll (found with Libra's //libra menuprobe,
// Dec 2026): FFXiMain + 0x668C00, two bytes. After a game update it may move; menu.offset(n) changes it.
#include <windows.h>
#include <cstdint>
#include <cstring>

struct lua_State;
using fn_createtable = void(__cdecl*)(lua_State*, int, int);
using fn_pushcclosure = void(__cdecl*)(lua_State*, int(__cdecl*)(lua_State*), int);
using fn_setfield = void(__cdecl*)(lua_State*, int, char const*);
using fn_gettop = int(__cdecl*)(lua_State*);
using fn_tonumber = double(__cdecl*)(lua_State*, int);
using fn_pushnumber = void(__cdecl*)(lua_State*, double);
using fn_pushstring = void(__cdecl*)(lua_State*, char const*);
static fn_createtable l_createtable;
static fn_pushcclosure l_pushcclosure;
static fn_setfield l_setfield;
static fn_gettop l_gettop;
static fn_tonumber l_tonumber;
static fn_pushnumber l_pushnumber;
static fn_pushstring l_pushstring;
static std::uintptr_t g_offset = 0x668C00;

static bool readable(std::uintptr_t a, std::size_t n) {
    MEMORY_BASIC_INFORMATION mbi;
    if (VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) != sizeof(mbi)) return false;
    if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS))) return false;
    return a + n <= reinterpret_cast<std::uintptr_t>(mbi.BaseAddress) + mbi.RegionSize;
}
// menu.spell() -> the spell id under the magic menu cursor (the last one it was on), or nothing
static int __cdecl lua_spell(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + g_offset, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(mod + g_offset));
    return 1;
}
// menu.ws() -> the weapon skill under the weapon skill menu cursor (the last one it was on): FFXiMain + 0x668268
static std::uintptr_t g_ws_offset = 0x668268;
static int __cdecl lua_ws(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + g_ws_offset, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(mod + g_ws_offset));
    return 1;
}
// menu.read(offset_in_FFXiMain, size) -> a number (for places found later with XiProbe)
static int __cdecl lua_read(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::uintptr_t const off = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    int const size = l_gettop(L) >= 2 ? static_cast<int>(l_tonumber(L, 2)) : 2;
    if (!mod || !readable(mod + off, size)) return 0;
    double v = size == 1 ? *reinterpret_cast<unsigned char const*>(mod + off) : size == 2 ? *reinterpret_cast<unsigned short const*>(mod + off)
        : *reinterpret_cast<unsigned int const*>(mod + off);
    l_pushnumber(L, v);
    return 1;
}
// menu.name() -> the open menu's name as the game calls it ("magic", "ability", "inventor", "bluequip"...), "" when
// none is open, or nothing if the place wasn't found. FFXiMain keeps a pointer to the top menu (found by the code
// pattern 8B480C85C974??8B510885D274??3B05, the address after it); the menu's header has the name at +0x46.
static std::uintptr_t g_menu_var = 0; static bool g_menu_tried = false;
static void find_menu_var() {
    if (g_menu_tried) return;
    g_menu_tried = true;
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + 0x3C, 4)) return;
    auto const nt = mod + *reinterpret_cast<DWORD const*>(mod + 0x3C);
    if (!readable(nt, sizeof(IMAGE_NT_HEADERS32))) return;
    std::size_t const size = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(nt)->OptionalHeader.SizeOfImage;
    static int const pat[] = {0x8B,0x48,0x0C,0x85,0xC9,0x74,-1,0x8B,0x51,0x08,0x85,0xD2,0x74,-1,0x3B,0x05};
    std::size_t const n = sizeof(pat) / sizeof(pat[0]);
    for (std::size_t pg = 0; pg + 0x1000 + 32 <= size; pg += 0x1000) {
        if (!readable(mod + pg, 0x1000 + 32)) continue;
        unsigned char const* b = reinterpret_cast<unsigned char const*>(mod + pg);
        for (std::size_t o = 0; o < 0x1000; ++o) {
            std::size_t k = 0;
            while (k < n && (pat[k] < 0 || b[o + k] == pat[k])) ++k;
            if (k == n) { g_menu_var = *reinterpret_cast<std::uintptr_t const*>(b + o + n); return; }
        }
    }
}
static int __cdecl lua_name(lua_State* L) {
    find_menu_var();
    if (!g_menu_var || !readable(g_menu_var, 4)) return 0;
    std::uintptr_t const obj = *reinterpret_cast<std::uintptr_t const*>(g_menu_var);
    std::uintptr_t const head = obj && readable(obj + 4, 4) ? *reinterpret_cast<std::uintptr_t const*>(obj + 4) : 0;
    if (!head || !readable(head + 0x46, 16)) { l_pushstring(L, ""); return 1; }
    char name[17]; std::memcpy(name, reinterpret_cast<void const*>(head + 0x46), 16); name[16] = 0;
    // "menu    magic   " -> "magic"
    char const* p = name; if (std::strncmp(p, "menu", 4) == 0) p += 4;
    while (*p == ' ') ++p;
    char out[17]; int k = 0;
    for (; *p && k < 16; ++p) out[k++] = (*p < 32 || *p > 126) ? '.' : *p;
    while (k > 0 && out[k - 1] == ' ') --k;
    out[k] = 0;
    l_pushstring(L, out);
    return 1;
}
// menu.chain(offset, add) -> the 2-byte value at [FFXiMain+offset]+add (the item cursor: [0x579398]+0x5A4)
static int __cdecl lua_chain(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::uintptr_t const off = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    std::uintptr_t const add = static_cast<std::uintptr_t>(l_tonumber(L, 2));
    if (!mod || !readable(mod + off, 4)) return 0;
    std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + off);
    if (!p || !readable(p + add, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(p + add));
    return 1;
}
static int __cdecl lua_offset(lua_State* L) {
    if (l_gettop(L) >= 1) g_offset = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    l_pushnumber(L, static_cast<double>(g_offset));
    return 1;
}
static bool bind() {
    static char const* const hosts[] = {"LuaCore.dll", "lua51.dll", "lua5.1.dll"};
    for (char const* h : hosts) {
        HMODULE m = GetModuleHandleA(h);
        if (!m) continue;
        l_createtable = reinterpret_cast<fn_createtable>(reinterpret_cast<void*>(GetProcAddress(m, "lua_createtable")));
        l_pushcclosure = reinterpret_cast<fn_pushcclosure>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushcclosure")));
        l_setfield = reinterpret_cast<fn_setfield>(reinterpret_cast<void*>(GetProcAddress(m, "lua_setfield")));
        l_gettop = reinterpret_cast<fn_gettop>(reinterpret_cast<void*>(GetProcAddress(m, "lua_gettop")));
        l_tonumber = reinterpret_cast<fn_tonumber>(reinterpret_cast<void*>(GetProcAddress(m, "lua_tonumber")));
        l_pushnumber = reinterpret_cast<fn_pushnumber>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushnumber")));
        l_pushstring = reinterpret_cast<fn_pushstring>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushstring")));
        if (l_createtable && l_pushcclosure && l_setfield && l_gettop && l_tonumber && l_pushnumber && l_pushstring) return true;
    }
    return false;
}
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu(lua_State* L) {
    if (!bind()) return 0;
    l_createtable(L, 0, 6);
    l_pushcclosure(L, lua_spell, 0);  l_setfield(L, -2, "spell");
    l_pushcclosure(L, lua_ws, 0);     l_setfield(L, -2, "ws");
    l_pushcclosure(L, lua_read, 0);   l_setfield(L, -2, "read");
    l_pushcclosure(L, lua_name, 0);   l_setfield(L, -2, "name");
    l_pushcclosure(L, lua_chain, 0);  l_setfield(L, -2, "chain");
    l_pushcclosure(L, lua_offset, 0); l_setfield(L, -2, "offset");
    return 1;
}
// the game keeps a loaded DLL locked: newer builds get new names
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu2(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu3(lua_State* L) { return luaopen__TimersMenu(L); }
