// Boots a generated Atari 7800 cartridge, the way Provenance's bridge drives the
// engine: load, reset, run frames, read the surface and sound, save and restore.
#include <libprosystem/ProSystem.h>
#include <libprosystem/Cartridge.h>
#include <libprosystem/Maria.h>
#include <libprosystem/Palette.h>
#include <libprosystem/Sound.h>

#include <algorithm>
#include <climits>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <unistd.h>
#include <vector>

static void fail(int code, const char *message) {
    fprintf(stderr, "smoke: %s\n", message);
    exit(code);
}

static const byte background = 0x94;  // a blue in the NTSC palette
static const uint save_size = 16453;  // a plain cartridge's state, as the bridge expects

// 16 KB, no header, mapped at $C000. It turns MARIA's DMA off, so every visible
// line shows the background colour, starts a pure tone on TIA channel 0, then
// counts in RAM forever.
static std::vector<byte> cartridge() {
    static const byte program[] = {
        0x78, 0xD8,              // sei, cld
        0xA9, 0x60, 0x85, 0x3C,  // CTRL = $60: DMA off
        0xA9, background, 0x85, 0x20,  // BACKGRND
        0xA9, 0x04, 0x85, 0x15,  // AUDC0 = pure tone
        0xA9, 0x10, 0x85, 0x17,  // AUDF0
        0xA9, 0x0F, 0x85, 0x19,  // AUDV0 = loudest
        // $C016: count loop passes in zero-page RAM, so the machine state moves on
        0xE6, 0x40,              // inc $40
        0xD0, 0x02,              // bne +2
        0xE6, 0x41,              // inc $41
        0x4C, 0x16, 0xC0,        // jmp $C016
    };
    static_assert(sizeof(program) == 0x16 + 9, "the jump must target the loop");
    std::vector<byte> rom(0x4000, 0xEA);
    std::copy(program, program + sizeof(program), rom.begin());
    for (int vector = 0x3FFA; vector < 0x4000; vector += 2) {  // NMI, RESET, IRQ -> $C000
        rom[vector] = 0x00;
        rom[vector + 1] = 0xC0;
    }
    return rom;
}

// The visible lines of some frames. The surface is filled with a value the
// cartridge never draws first, so a frame that draws nothing can't pass by
// leaving the previous frame in place.
static std::vector<byte> run_frames(int count) {
    static const byte sentinel = 0x5A;
    const byte input[17] = {};
    const uint width = maria_visibleArea.GetLength();
    const byte *start = maria_surface + (maria_visibleArea.top - maria_displayArea.top) * width;
    const byte *end = start + (maria_visibleArea.bottom - maria_visibleArea.top + 1) * width;
    std::vector<byte> output;
    for (int i = 0; i < count; i++) {
        std::fill(maria_surface, maria_surface + MARIA_SURFACE_SIZE, sentinel);
        prosystem_ExecuteFrame(input);
        if (std::count(start, end, sentinel)) fail(8, "a frame left visible pixels undrawn");
        output.insert(output.end(), start, end);
    }
    return output;
}

static bool load_cartridge(const std::vector<byte> &rom) {
    char path[] = "/tmp/prosystem-smoke-XXXXXX";
    const int fd = mkstemp(path);
    if (fd < 0) fail(1, "mkstemp failed");
    if (write(fd, rom.data(), rom.size()) != (ssize_t)rom.size() || close(fd)) fail(2, "writing the cartridge failed");
    const bool loaded = cartridge_Load(path);
    unlink(path);
    return loaded;
}

// A state the engine must refuse, and refuse without touching the machine.
static void expect_rejected(std::vector<byte> state, int code, const char *message) {
    std::vector<byte> now(save_size), after(save_size);
    if (!prosystem_Save_buffer(now.data())) fail(10, "prosystem_Save_buffer failed");
    if (prosystem_Load_buffer(state.data())) fail(code, message);
    if (!prosystem_Save_buffer(after.data())) fail(10, "prosystem_Save_buffer failed");
    if (after != now) fail(code, "a rejected state changed the machine");
}

int main() {
    if (!load_cartridge(cartridge())) fail(3, "cartridge_Load failed");
    sound_SetSampleRate(48000);
    prosystem_Reset();
    if (!prosystem_active) fail(4, "prosystem_Reset left the system inactive");

    run_frames(20);  // let the power-on state settle
    byte sound[8192];
    int lowest = INT_MAX, highest = INT_MIN;
    for (int i = 0; i < 10; i++) {
        run_frames(1);
        const uint length = sound_Store(sound);
        if (length == 0 || length > sizeof(sound)) fail(5, "no audio samples");
        for (uint s = 0; s < length; s++) {
            lowest = std::min<int>(lowest, sound[s]);
            highest = std::max<int>(highest, sound[s]);
        }
    }
    if (highest - lowest < 32) fail(6, "the TIA tone is silent");

    const std::vector<byte> frame = run_frames(1);
    if (std::any_of(frame.begin(), frame.end(), [](byte pixel) { return pixel != background; }))
        fail(7, "the visible frame is not the background colour");
    const int red = palette_data[background * 3], green = palette_data[background * 3 + 1],
              blue = palette_data[background * 3 + 2];
    if (!(blue > red && blue > green)) fail(9, "the background colour is not blue");

    // A loaded state must restore the machine and replay the same frames. The
    // machine states after the replay aren't compared: a state doesn't keep the
    // CPU's leftover cycles, so the replay can end its last frame an instruction
    // away from the original.
    std::vector<byte> before(save_size), first(save_size);
    if (!prosystem_Save_buffer(before.data())) fail(10, "prosystem_Save_buffer failed");
    const std::vector<byte> played = run_frames(5);
    if (!prosystem_Save_buffer(first.data())) fail(10, "prosystem_Save_buffer failed");
    if (first == before) fail(11, "emulation did not change the machine");
    if (!prosystem_Load_buffer(before.data())) fail(12, "prosystem_Load_buffer failed");
    std::vector<byte> restored(save_size);
    if (!prosystem_Save_buffer(restored.data())) fail(10, "prosystem_Save_buffer failed");
    if (restored != before) fail(14, "a loaded state did not restore the machine");
    if (run_frames(5) != played) fail(13, "a loaded state drew different frames");

    // States from another version, or with a RIOT timer the engine can't run,
    // are refused before anything is changed.
    std::vector<byte> bad = before;
    bad[16] = 2;  // version
    expect_rejected(bad, 15, "a state with an unknown version was accepted");
    bad = before;
    const size_t riot = save_size - 8;
    bad[riot + 2] = 1;               // timing
    bad[riot + 6] = bad[riot + 7] = 0;  // clocks
    expect_rejected(bad, 16, "a state with a stopped RIOT clock was accepted");

    // Other sample rates give a second's worth of samples per second of frames.
    sound_SetSampleRate(22050);
    uint samples = 0;
    for (uint i = 0; i < prosystem_frequency; i++) {
        run_frames(1);
        samples += sound_Store(sound);
    }
    if (samples != 22050) fail(17, "22050 Hz audio has the wrong sample count");
    sound_SetSampleRate(48000);

    // A SuperCart header on a short image must not read past the image, on
    // reset or on a bank switch. Under AddressSanitizer this fails loudly.
    std::vector<byte> shortcart(128 + 20000, 0xEA);
    const char *magic = "ATARI7800";
    std::copy(magic, magic + 9, shortcart.begin() + 1);
    shortcart[53] = 0;
    shortcart[54] = 2;  // SuperCart
    if (!load_cartridge(shortcart)) fail(18, "a short SuperCart image did not load");
    prosystem_Reset();
    for (byte bank = 0; bank < 9; bank++) cartridge_StoreBank(bank);
    const byte idle[17] = {};
    for (int i = 0; i < 2; i++) prosystem_ExecuteFrame(idle);

    // A state naming a bank past the image's end is refused.
    std::vector<byte> banked(save_size);
    if (!prosystem_Save_buffer(banked.data())) fail(10, "prosystem_Save_buffer failed");
    banked[16 + 1 + 4 + 32 + 7] = 7;  // bank 7 starts at 112 KB, past the 20 KB image
    expect_rejected(banked, 19, "a state with a missing ROM bank was accepted");

    puts("smoke: ok");
    return 0;
}
