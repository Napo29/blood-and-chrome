/* final-chapter-gang: lets the player stay in the Final Chapter clubhouses without trespass alerts.
 * GTA VI 1.0.2.1, VISE plugin. Does nothing on any other game version.
 * Only writes to the area rules of these clubhouses, and restores them when the player leaves. */
#include <vise.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

#include <windows.h>
static int RD(uint64_t at, void *out, size_t n)
{
    SIZE_T got = 0;
    if (at < 0x10000 || at > 0x7FFFFFFFFFFFull) return 0;
    return ReadProcessMemory(GetCurrentProcess(), (LPCVOID)at, out, n, &got) && got == n;
}

static int WR(uint64_t at, const void *in, size_t n)
{
    MEMORY_BASIC_INFORMATION m;
    if (at < 0x10000 || !VirtualQuery((LPCVOID)at, &m, sizeof m)) return 0;
    if (m.State != MEM_COMMIT || !(m.Protect & (PAGE_READWRITE | PAGE_WRITECOPY)) || (m.Protect & PAGE_GUARD)) return 0;
    if (n == 8) { InterlockedExchange64((volatile LONG64 *)at, *(const LONG64 *)in); return 1; }
    if (n == 1) { *(volatile unsigned char *)at = *(const unsigned char *)in; return 1; }
    return 0;
}

#define STAMP 0x6AF783D4u
#define IMAGE 184995840ull
#define G_AREAS   0x0AB5D228ull
#define G_RULES   0x0A9E9068ull
#define G_PLAYER  0x0AB56E38ull
#define G_STRIDE  0x0ABBEECCull
#define G_SLOTS   0x0ABBEED8ull
#define G_POOL    0x0ABBEEE8ull
#define VT_NEVER  0x0660BBD0ull
#define VT_ALWAYS 0x0660BB70ull

static const vise_host_api_v1 *H;
static vise_handle_t tick_h, ev_h;
static uint64_t B, always_at;
static int usable, near_hq, inside, applied;
static double silent = 99, wait_s, clock_s;

typedef struct { uint32_t key; int rule; unsigned char kind; uint64_t old, now; } patch_t;
static patch_t P[64];
static int nP;
static uint32_t areas[48];
static int nA;

static void say(const char *f, ...)
{
    char t[400];
    va_list a;
    va_start(a, f);
    vsnprintf(t, sizeof t, f, a);
    va_end(a);
    vise_str_view_t v = { t, strlen(t) };
    H->log(H->ctx, VISE_LOG_INFO, v);
}
static uint32_t r32(uint64_t at) { uint32_t v = 0; return RD(at, &v, 4) ? v : 0; }
static uint64_t r64(uint64_t at) { uint64_t v = 0; return RD(at, &v, 8) ? v : 0; }
static uint16_t r16(uint64_t at) { uint16_t v = 0; return RD(at, &v, 2) ? v : 0; }
static int r8(uint64_t at) { unsigned char v = 0; return RD(at, &v, 1) ? v : -1; }

static int code_is(uint64_t vt, const unsigned char *c, size_t n)
{
    unsigned char b[8];
    uint64_t f = r64(vt + 0x20);
    return f && RD(f, b, n) && !memcmp(b, c, n);
}

static uint64_t find_area(uint32_t id)
{
    uint32_t n = r32(B + G_AREAS), h, i, k;
    uint64_t tab = r64(B + G_AREAS + 8);
    if (!n || (n & (n - 1)) || !tab) return 0;
    h = (id >> 16) ^ id; h *= 0x85ebca6bu; h ^= h >> 13; h *= 0xc2b2ae35u; h ^= h >> 16;
    for (i = h & (n - 1), k = 0; k < 128; k++, i = (i + 1) & (n - 1)) {
        uint32_t key = r32(tab + 16ull * i);
        if (!key) return 0;
        if (key == id) return r64(tab + 16ull * i + 8);
    }
    return 0;
}

static uint64_t find_rule(uint32_t key)
{
    uint64_t arr = r64(B + G_RULES);
    int n = r16(B + G_RULES + 8), i;
    if (!arr || n > 1024) return 0;
    for (i = 0; i < n; i++)
        if (r32(arr + 64ull * i) == key) return arr + 64ull * i;
    return 0;
}

static uint64_t find_always(void)
{
    uint64_t arr = r64(B + G_RULES);
    int n = r16(B + G_RULES + 8), i, k, c;
    for (i = 0; arr && i < n && i < 1024; i++) {
        uint64_t rules = r64(arr + 64ull * i + 8);
        int m = r16(arr + 64ull * i + 16);
        for (k = 0; rules && k < m && k < 16; k++)
            for (c = 8; c <= 16; c += 8) {
                uint64_t o = r64(rules + 32ull * k + c);
                if (o && r64(o) == B + VT_ALWAYS) return o;
            }
    }
    return 0;
}

static void add(uint32_t key, int rule, unsigned char kind, uint64_t old, uint64_t now)
{
    if (nP < 64) { P[nP].key = key; P[nP].rule = rule; P[nP].kind = kind; P[nP].old = old; P[nP].now = now; nP++; }
}
static int have(uint32_t key, int rule, unsigned char kind)
{
    for (int i = 0; i < nP; i++) if (P[i].key == key && P[i].rule == rule && P[i].kind == kind) return 1;
    return 0;
}

static void open_rule(uint32_t key)
{
    uint64_t e = find_rule(key), rules;
    int n, k, t;
    if (!e) return;
    t = r8(e + 0x39);
    if (t == 1 && !have(key, -1, 0)) {
        unsigned char z = 0;
        if (WR(e + 0x39, &z, 1)) { add(key, -1, 0, 1, 0); say("[gang] regle %08X : menace levee", key); }
        else say("[gang] regle %08X : ecriture refusee", key);
    }

    t = r8(e + 0x1C);
    if (t >= 0 && (t & 0x18) && !have(key, -1, 2)) {
        unsigned char v = (unsigned char)(t & ~0x18);
        if (WR(e + 0x1C, &v, 1)) { add(key, -1, 2, (uint64_t)t, v); say("[gang] regle %08X : sauvegarde permise", key); }
    }
    t = r8(e + 0x1D);
    if (t >= 0 && (t & 1) && !have(key, -1, 3)) {
        unsigned char v = (unsigned char)(t & ~1);
        if (WR(e + 0x1D, &v, 1)) { add(key, -1, 3, (uint64_t)t, v); say("[gang] regle %08X : tension levee", key); }
    }
    rules = r64(e + 8);
    n = r16(e + 16);
    for (k = 0; rules && k < n && k < 16; k++) {
        uint64_t at = rules + 32ull * k + 8, c1 = r64(at), c2 = r64(at + 8);
        if (!c1 || !c2 || have(key, k, 1)) continue;
        if (c1 == always_at) continue;
        if (WR(at, &always_at, 8)) { add(key, k, 1, c1, always_at); say("[gang] regle %08X : acces permis", key); }
    }
}

static void open_area(uint32_t id)
{
    uint64_t a = find_area(id), ex;
    uint32_t n, i;
    if (!a) return;
    n = r32(a + 0x24);
    ex = r64(a + 0x28);
    for (i = 0; ex && i < n && i < 40; i++) {
        uint64_t x = r64(ex + 8ull * i), f = r64(r64(x) + 0x20);
        unsigned char c[5];
        uint32_t kind;
        if (!x || !f || !RD(f, c, 5) || c[0] != 0xB8) continue;
        memcpy(&kind, c + 1, 4);
        if (kind == 0x2D) {
            uint64_t list = r64(x + 8);
            int m = r16(x + 16), q;
            for (q = 0; list && q < m && q < 16; q++) open_rule(r32(list + 24ull * q + 16));
        }
    }
}

static void close_all(const char *why)
{
    int back = 0, i;
    if (!nP) return;
    for (i = nP - 1; i >= 0; i--) {
        uint64_t e = find_rule(P[i].key);
        if (!e) continue;
        if (P[i].kind != 1) {
            uint64_t at = e + (P[i].kind == 0 ? 0x39 : P[i].kind == 2 ? 0x1C : 0x1D);
            unsigned char o = (unsigned char)P[i].old;
            if (r8(at) == (int)P[i].now && WR(at, &o, 1)) back++;
        } else {
            uint64_t rules = r64(e + 8);
            if (rules && P[i].rule < r16(e + 16) && r64(rules + 32ull * P[i].rule + 8) == P[i].now
                && WR(rules + 32ull * P[i].rule + 8, &P[i].old, 8)) back++;
        }
    }
    say("[gang] regles d'origine remises : %d sur %d (%s)", back, nP, why);
    nP = 0;
}

static uint64_t my_record(void)
{
    uint64_t me = r64(B + G_PLAYER), slots, pool;
    uint32_t id, ix;
    if (!me || r8(me + 0x30) != 3) return 0;
    id = r32(me + 0x9C);
    if ((id & 0x3E0000u) != 0x60000u) return 0;
    slots = r64(B + G_SLOTS);
    pool = r64(B + G_POOL);
    if (!slots || !pool) return 0;
    ix = r16(slots + 2ull * (uint32_t)((id & 0x1FFFFu) * r32(B + G_STRIDE) + 0x10));
    if (ix == 0xFFFF) return 0;
    return r64(pool + 0x100) + ix * r64(pool + 0x108);
}

static void learn(void)
{
    uint64_t c = my_record(), d;
    uint32_t n, k, i, q;
    if (!c) return;
    n = r32(c + 0x1E0);
    d = r64(c + 0x1E8);
    for (k = 0; d && k < n && k < 4; k++) {
        unsigned char ctl[16];
        uint64_t b = d + 0x1B10ull * k;
        if (!RD(b, ctl, 16)) continue;
        for (i = 0; i < 16; i++) {
            uint64_t e = b + 0x10 + 0x1B0ull * i;
            uint32_t m;
            if (ctl[i] & 0x80) continue;
            m = r32(e + 8);
            for (q = 0; q < m && q < 8; q++) {
                uint32_t id = r32(e + 0x0C + 0x34ull * q + 4);
                int j, known = 0;
                if (!id) continue;
                for (j = 0; j < nA; j++) if (areas[j] == id) known = 1;
                if (!known && nA < 48) { areas[nA++] = id; say("[gang] zone du club apprise : %08X", id); }
            }
        }
    }
}

static void step(void)
{
    if (!usable) return;
    if (near_hq && silent < 6) {
        int i;
        if (!always_at || r64(always_at) != B + VT_ALWAYS) always_at = find_always();
        if (!always_at) return;
        if (inside) learn();
        for (i = 0; i < nA; i++) open_area(areas[i]);
        applied = 1;
    } else if (applied) {
        applied = 0;
        close_all(silent < 6 ? "tu t'eloignes" : "le script ne parle plus");
    }
}

static void VISE_CALL on_tick(void *u, double dt)
{
    (void)u;
    silent += dt; wait_s += dt; clock_s += dt;
    if (wait_s < 0.25) return;
    wait_s = 0;
    step();
}

static void VISE_CALL on_word(void *u, vise_str_view_t name, vise_str_view_t p)
{
    int v = 0;
    (void)u; (void)name;
    if (p.data && p.len) v = p.data[0] - '0';
    near_hq = v == 1 || v == 2;
    inside = v == 2;
    silent = 0;
}

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *host, vise_plugin_info_v1 *info)
{
    static const unsigned char no[] = { 0x31, 0xC0, 0xC3 }, yes[] = { 0xB0, 0x01, 0xC3 };
    vise_target_image_info_v1 im;
    vise_status_t st;
    static const char ev[] = "fc_zone";
    vise_str_view_t evn = { ev, sizeof ev - 1 };
    if (!vise_host_compatible(host)) return VISE_ERR_ABI_MISMATCH;
    if (!info || !host->log || !host->register_tick || !host->subscribe_event || !host->target_image) return VISE_ERR_INVALID_ARG;
    if (H) return VISE_ERR_ALREADY_REGISTERED;
    H = host;
    usable = near_hq = inside = applied = nP = 0; silent = 99; wait_s = 0; always_at = 0;
    memset(&im, 0, sizeof im);
    im.size = sizeof im;
    if (host->target_image(host->ctx, &im) == VISE_OK && im.coff_timestamp == STAMP && im.image_size == IMAGE) {
        B = im.base_address;
        usable = code_is(B + VT_NEVER, no, 3) && code_is(B + VT_ALWAYS, yes, 3);
    }
    nA = 0;
    areas[nA++] = 0x0274D306u;
    areas[nA++] = 0xF3FD370Cu; areas[nA++] = 0x43F84B8Au; areas[nA++] = 0x92E87EE7u; areas[nA++] = 0xDDDE0598u;
    areas[nA++] = 0x907121F2u;
    st = host->register_tick(host->ctx, on_tick, NULL, &tick_h);
    if (st != VISE_OK) { H = NULL; return st; }
    st = host->subscribe_event(host->ctx, evn, on_word, NULL, &ev_h);
    if (st != VISE_OK) { host->unregister_tick(host->ctx, tick_h); H = NULL; return st; }
    memset(info, 0, sizeof *info);
    info->size = sizeof *info;
    info->abi_major = VISE_ABI_MAJOR;
    info->abi_minor = VISE_ABI_MINOR;
    info->name.data = "final-chapter-gang"; info->name.len = 18;
    info->version.data = "1.1.0"; info->version.len = 5;
    info->author.data = "Napo"; info->author.len = 4;
    say("[gang] plugin v1.1.0 pret, version du jeu %s", usable ? "reconnue" : "INCONNUE : je n'ecris rien");
    return VISE_OK;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *host)
{
    if (!H || host != H) return;
    if (usable) close_all("arret");
    host->unsubscribe_event(host->ctx, ev_h);
    host->unregister_tick(host->ctx, tick_h);
    H = NULL;
}
