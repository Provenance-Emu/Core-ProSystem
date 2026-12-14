// ----------------------------------------------------------------------------
//   ___  ___  ___  ___       ___  ____  ___  _  _
//  /__/ /__/ /  / /__  /__/ /__    /   /_   / |/ /
// /    / \  /__/ ___/ ___/ ___/   /   /__  /    /  emulator
//
// ----------------------------------------------------------------------------
// Copyright 2005 Greg Stanton
// 
// This program is free software; you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 2 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program; if not, write to the Free Software
// Foundation, Inc., 675 Mass Ave, Cambridge, MA 02139, USA.
// ----------------------------------------------------------------------------
// Sound.cpp
// ----------------------------------------------------------------------------
#include "Sound.h"

#define MAX_BUFFER_SIZE 8192

typedef struct
{
    uint nSamplesPerSec;
    word nChannels;
    word wBitsPerSample;
} SOUNDCONFIG;

static const SOUNDCONFIG soundDefaults = {48000, 1, 8};
static SOUNDCONFIG sound_format = soundDefaults;

// ----------------------------------------------------------------------------
// GetSampleLength
// ----------------------------------------------------------------------------
static uint sound_GetSampleLength(uint length, uint unit, uint unitMax)
{
    uint sampleLength = length / unitMax;
    uint sampleRemain = length % unitMax;

    if(sampleRemain != 0 && sampleRemain >= unit)
    {
        sampleLength++;
    }

    return sampleLength;
}

// ----------------------------------------------------------------------------
// Resample
// ----------------------------------------------------------------------------
static void sound_Resample(const byte *source, uint sourceLength, byte *target, int length)
{
    long long measurement = sound_format.nSamplesPerSec;
    uint sourceIndex = 0;
    int targetIndex = 0;
    const long long max = ((long long)prosystem_frequency * prosystem_scanlines) << 1;

    while(targetIndex < length)
    {
        if(measurement >= max)
        {
            // Rounding can ask for one sample past the frame; repeat the last.
            target[targetIndex++] = source[sourceIndex < sourceLength? sourceIndex: sourceLength - 1];
            measurement -= max;
        }
        else
        {
            sourceIndex++;
            measurement += sound_format.nSamplesPerSec;
        }
    }
}

// ----------------------------------------------------------------------------
// Store
// ----------------------------------------------------------------------------
uint sound_Store(byte *out_buffer)
{
    memset(out_buffer, 0, MAX_BUFFER_SIZE);
    if(prosystem_frequency == 0 || sound_format.nSamplesPerSec == 0)
    {
        return 0;
    }
    // Carry the fraction of a sample across frames so a second of frames
    // gives exactly the configured rate (22050 Hz at 60 fps: 367 or 368).
    static uint remainder = 0;
    const uint total = sound_format.nSamplesPerSec + remainder;
    uint length = total / prosystem_frequency;
    remainder = total % prosystem_frequency;
    if(length > MAX_BUFFER_SIZE)
    {
        length = MAX_BUFFER_SIZE;
    }
    // The chips write two samples per scanline; read only this frame's.
    uint frameSamples = prosystem_scanlines * 2;
    if(frameSamples == 0 || frameSamples > TIA_BUFFER_SIZE)
    {
        frameSamples = TIA_BUFFER_SIZE;
    }
    sound_Resample(tia_buffer, frameSamples, out_buffer, length);

    // Ballblazer, Commando, various homebrew and hacks
    if(cartridge_pokey)
    {
        byte pokeySample[MAX_BUFFER_SIZE];
        memset(pokeySample, 0, MAX_BUFFER_SIZE);
        sound_Resample(pokey_buffer, frameSamples, pokeySample, length);

        for(uint index = 0; index < length; index++)
        {
            // Average in a wider type: TIA and POKEY together can pass 255.
            out_buffer[index] = (byte)(((uint)out_buffer[index] + pokeySample[index]) / 2);
        }
    }

    return length;
}

// ----------------------------------------------------------------------------
// SetSampleRate
// ----------------------------------------------------------------------------
void sound_SetSampleRate(uint rate)
{
    // Keep the rate where a frame's samples fit the output buffer.
    const uint SOUND_MIN_RATE = 8000, SOUND_MAX_RATE = 192000;
    sound_format.nSamplesPerSec = rate < SOUND_MIN_RATE? SOUND_MIN_RATE: rate > SOUND_MAX_RATE? SOUND_MAX_RATE: rate;
}

// ----------------------------------------------------------------------------
// GetSampleRate
// ----------------------------------------------------------------------------
uint sound_GetSampleRate()
{
    return sound_format.nSamplesPerSec;
}
