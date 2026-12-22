/* private_domicile_rest (rv_rest in the log): tells the game that a character slept, the way its own bed does.
 *
 * Private research plugin for VISE 0.9.5 / GTA VI 1.0.2.1 (Xbox build, larp image
 * of 184995840 bytes; any other build and the plugin stays idle).
 *
 * The game marks a character "Tired" when the time of their last night in a real
 * bed (key 8 of a small per-character table in the story data) is 48 game hours old.
 * Only the game's own bed script writes that time. private_domicile.luau sends
 *     vise.events.emit("rv_rest:slept", { id = n, stamp = <game seconds>, who = "jason" | "lucia" })
 * after a night in the RV, and this plugin writes that stamp into the table, nothing else.
 * It answers with "rv_rest:done" { id, who, result }. With dry = true it only reports what it found.
 *
 * Checks before the one 32-bit write:
 *  - exact game image size; arena pointer and size inside sane limits;
 *  - the character's own record (character + scope hash) is found exactly once;
 *  - the one table of the right type whose key-9 value is closest to that record's copy (within a day, no tie);
 *  - the stored time is older than the new one, by less than 90 days;
 *  - the write is a compare-and-swap, so a value the game changed meanwhile is left alone.
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vise.h>

#define IMAGE_SIZE 184995840ull
#define RVA_ARENA_BASE 0xABCE178ull
#define RVA_ARENA_SIZE 0xABCE1B0ull
#define RVA_MAP_TYPE 0xABC4750ull
#define MAX_ARENA (64ull << 20)
#define KEY_SLEPT 8u
#define KEY_OTHER 9u
#define MAX_GAP (90u * 24u * 3600u)
#define COPY_SLACK (24u * 3600u)

static const vise_host_api_v1 *g_host;
static vise_handle_t g_sub;
static uint64_t g_image;
static double g_last_id = -1;

static void say(vise_log_level_t level, const char *text)
{
    vise_str_view_t v = {text, strlen(text)};
    g_host->log(g_host->ctx, level, v);
}

/* Reads from this process without faulting on a bad address. */
static int peek(uint64_t at, void *out, size_t n)
{
    SIZE_T got = 0;
    return ReadProcessMemory(GetCurrentProcess(), (LPCVOID)(uintptr_t)at, out, n, &got) && got == n;
}

static uint32_t u32(const uint8_t *a, size_t o) { uint32_t v; memcpy(&v, a + o, 4); return v; }
static uint64_t u64(const uint8_t *a, size_t o) { uint64_t v; memcpy(&v, a + o, 8); return v; }

/* Finds the key-8 entry of one character's table. Returns its live address or 0, with a reason. */
static uint64_t find_entry(int lucia, uint32_t *old_out, char *why, size_t why_cap)
{
    const uint32_t character = lucia ? 0xD058819Fu : 0x072B3FF4u;
    const uint32_t scope = lucia ? 0xB3634B85u : 0x25350E5Cu;
    uint64_t base = 0, size = 0, result = 0;
    if (!peek(g_image + RVA_ARENA_BASE, &base, 8) || !peek(g_image + RVA_ARENA_SIZE, &size, 8) || !base ||
        size < 0x10000 || size > MAX_ARENA) {
        snprintf(why, why_cap, "story data not found");
        return 0;
    }
    uint8_t *a = (uint8_t *)malloc((size_t)size);
    if (!a) {
        snprintf(why, why_cap, "out of memory");
        return 0;
    }
    memset(a, 0, (size_t)size);
    for (uint64_t o = 0; o < size; o += 65536) {
        size_t n = (size_t)(size - o < 65536 ? size - o : 65536);
        peek(base + o, a + o, n);
    }

    /* The character's record: {.., character @12, index @16, scope @20, .., copy of key 8 @0x78, of key 9 @0x7c}. */
    int owners = 0;
    uint32_t copy9 = 0;
    for (size_t i = 0; i + 0x80 <= size; i += 8) {
        if (u32(a, i + 12) == character && u32(a, i + 20) == scope && u32(a, i + 16) <= 1u) {
            ++owners;
            copy9 = u32(a, i + 0x7c);
        }
    }
    if (owners != 1) {
        snprintf(why, why_cap, "character record found %d times", owners);
        goto done;
    }

    /* Tables: {type, count u32, capacity u32, stride u64 = 8, flags, descriptor, then {value u32, key u32}...}. */
    const uint64_t type = g_image + RVA_MAP_TYPE;
    int matches = 0;
    size_t hit = 0;
    uint32_t best = 0xFFFFFFFFu;
    for (size_t i = 0; i + 40 <= size; i += 8) {
        if (u64(a, i) != type || u64(a, i + 16) != 8)
            continue;
        uint32_t count = u32(a, i + 8);
        if (count < 2 || count > 32 || i + 40 + 8ull * count > size)
            continue;
        size_t slept = 0;
        int has_other = 0;
        uint32_t other = 0;
        for (uint32_t k = 0; k < count; ++k) {
            size_t e = i + 40 + 8ull * k;
            if (u32(a, e + 4) == KEY_SLEPT)
                slept = e;
            if (u32(a, e + 4) == KEY_OTHER) {
                has_other = 1;
                other = u32(a, e);
            }
        }
        /* The record's key-9 copy equals the table's or runs a little ahead (seen: 0 and 1518 s). The closest one wins;
         * a tie is refused. */
        uint32_t ahead = copy9 - other;
        if (slept && has_other && ahead <= COPY_SLACK) {
            if (ahead < best) {
                best = ahead;
                matches = 1;
                hit = slept;
            } else if (ahead == best) {
                ++matches;
            }
        }
    }
    if (matches != 1) {
        snprintf(why, why_cap, "rest table found %d times", matches);
        goto done;
    }
    *old_out = u32(a, hit);
    result = base + hit;
done:
    free(a);
    return result;
}

static double number_after(const char *json, size_t len, const char *key)
{
    char buf[1024];
    size_t n = len < sizeof buf - 1 ? len : sizeof buf - 1;
    memcpy(buf, json, n);
    buf[n] = 0;
    const char *p = strstr(buf, key);
    if (!p)
        return -1;
    p = strchr(p + strlen(key), ':');
    return p ? strtod(p + 1, NULL) : -1;
}

static void answer(double id, const char *who, const char *result)
{
    char json[512];
    snprintf(json, sizeof json, "{\"id\":%.0f,\"who\":\"%s\",\"result\":\"%s\"}", id, who, result);
    vise_str_view_t name = {"rv_rest:done", 12}, payload = {json, strlen(json)};
    g_host->emit_event(g_host->ctx, name, payload, VISE_EVENT_EMIT_DEFERRED);
    char line[600];
    snprintf(line, sizeof line, "rv_rest: %s %s", who, result);
    say(VISE_LOG_INFO, line);
}

static void VISE_CALL on_slept(void *user, vise_str_view_t name, vise_str_view_t payload)
{
    char why[160] = "", result[200];
    (void)user;
    (void)name;
    if (!payload.data || !payload.len || payload.len > 1000)
        return;
    double id = number_after(payload.data, payload.len, "\"id\"");
    double stamp = number_after(payload.data, payload.len, "\"stamp\"");
    char text[1024];
    memcpy(text, payload.data, payload.len);
    text[payload.len] = 0;
    int lucia = strstr(text, "\"lucia\"") != NULL;
    const char *who = lucia ? "lucia" : strstr(text, "\"jason\"") ? "jason" : NULL;
    if (!who || id < 0) {
        answer(id, "?", "bad request");
        return;
    }
    if (id == g_last_id) /* the same night sent twice */
        return;
    g_last_id = id;
    if (stamp < 1e6 || stamp > 4e9) {
        answer(id, who, "bad time");
        return;
    }
    uint32_t now = (uint32_t)stamp, old = 0;
    uint64_t at = find_entry(lucia, &old, why, sizeof why);
    if (!at) {
        answer(id, who, why);
        return;
    }
    if (strstr(text, "\"dry\":true")) {
        snprintf(result, sizeof result, "dry run: entry at %llx holds %x", (unsigned long long)at, old);
        answer(id, who, result);
        return;
    }
    if (old >= now || now - old > MAX_GAP) {
        snprintf(result, sizeof result, "left alone: stored %x, new %x", old, now);
        answer(id, who, result);
        return;
    }
    MEMORY_BASIC_INFORMATION mbi;
    uint32_t key = 0;
    if (!VirtualQuery((LPCVOID)(uintptr_t)at, &mbi, sizeof mbi) || mbi.State != MEM_COMMIT ||
        !(mbi.Protect & (PAGE_READWRITE | PAGE_EXECUTE_READWRITE)) || !peek(at + 4, &key, 4) || key != KEY_SLEPT) {
        answer(id, who, "entry not writable");
        return;
    }
    LONG was = InterlockedCompareExchange((volatile LONG *)(uintptr_t)at, (LONG)now, (LONG)old);
    if ((uint32_t)was != old)
        snprintf(result, sizeof result, "changed meanwhile (%x), left alone", (uint32_t)was);
    else
        snprintf(result, sizeof result, "rested: %x -> %x", old, now);
    answer(id, who, result);
}

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *host, vise_plugin_info_v1 *info)
{
    vise_target_image_info_v1 img;
    memset(&img, 0, sizeof img);
    img.size = sizeof img;
    if (!vise_host_compatible(host) || host->abi_minor < 3)
        return VISE_ERR_ABI_MISMATCH;
    if (!info)
        return VISE_ERR_INVALID_ARG;
    if (g_host)
        return VISE_ERR_ALREADY_REGISTERED;
    vise_plugin_info_v1 me = {sizeof me, VISE_ABI_MAJOR, VISE_ABI_MINOR,
                              {"rv_rest", 7}, {"0.1.1", 5}, {"local research", 14}};
    *info = me;
    g_host = host;
    if (host->target_image(host->ctx, &img) != VISE_OK || img.image_size != IMAGE_SIZE) {
        say(VISE_LOG_WARN, "rv_rest: not the 1.0.2.1 game image, staying idle");
        return VISE_OK;
    }
    g_image = img.base_address;
    vise_str_view_t name = {"rv_rest:slept", 13};
    if (host->subscribe_event(host->ctx, name, on_slept, NULL, &g_sub) != VISE_OK) {
        say(VISE_LOG_ERROR, "rv_rest: could not listen for rv_rest:slept");
        return VISE_OK;
    }
    say(VISE_LOG_INFO, "rv_rest: ready");
    return VISE_OK;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *host)
{
    if (host != g_host)
        return;
    if (g_sub.id)
        host->unsubscribe_event(host->ctx, g_sub);
    memset(&g_sub, 0, sizeof g_sub);
    g_host = NULL;
}
