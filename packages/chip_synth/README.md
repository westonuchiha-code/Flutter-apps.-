# chip_synth

Pure-Dart real-time retro sound chip emulations (moved out of the Optical
Theremin so other apps can share it). See `lib/src/catalog.dart` for the chips
and sounds, `lib/src/engine.dart` for the single-voice engine and effects.

## Chips (`chipCatalog` ids)

| id | Machine | Chip |
|----|---------|------|
| `gb` | Game Boy | DMG APU |
| `nes` | NES | Ricoh 2A03 |
| `sid` | Commodore 64 | MOS 6581 SID |
| `ay` | ZX Spectrum | AY-3-8910 |
| `sms` | Master System | SN76489 |
| `tia` | Atari 2600 | TIA |
| `wsg` | Arcade | Namco WSG |
| `fm` | Genesis | YM2612 (4-op OPN2) |
| `speech` | Speech | TMS5220 |
| `vrc6` | Famicom + VRC6 | Konami VRC6 + the 2A03 (`lib/src/chips_ext/vrc6.dart`) |
| `scc` | MSX + SCC | Konami SCC, ch 4/5 share a wave (`scc.dart`) |
| `pce` | PC Engine | HuC6280 PSG: 5-bit waves, 1.5 dB steps, balance, noise, LFO (`huc6280.dart`) |
| `pokey` | Atari 800 | POKEY: poly counters, 16-bit pairs, high-pass (`pokey.dart`) |
| `opl2` / `opl2drums` | AdLib | YM3812 OPL2, 9 FM channels / rhythm mode (`opl2.dart`) |
| `paula` | Amiga | Paula: 8-bit samples, periods, L R R L, A500 + LED filters (`paula.dart`) |
| `snes` | Super Nintendo | S-DSP: BRR, Gaussian, ADSR/GAIN, echo + FIR (`snes.dart`) |

Each chip keeps the hardware's quirks on purpose: register-quantized pitch,
the real volume steps, frame-rate register updates and the machine's output
filter. Sources are noted at the top of each file.

## Single voices and whole machines

* `chip.create(patchId, sampleRate)` gives one `ChipVoice`; call
  `latch(hz, level, timbre)` once per frame and `next()` per sample
  (`SynthEngine` / `PolySynth` do this for the synth apps).
* `chip.machine(sampleRate)` gives a `ChipMachine` with every hardware
  channel (`chip.channels`: name, `ChannelKind`, allowed patches, pan,
  level). `latch(channel, hz, level, timbre)` per tick, `setPatch`, and
  `render(out, frames)` mixes them with the hardware's levels, panning and
  output filter. The digital mix of all channels at full volume is exactly
  full scale, and `outputGain` leaves room for the analog filter, so a
  machine never clips.
* Register-level access for trackers: e.g. `(m as ChipMixer).voices[i]`
  cast to `Vrc6Pulse`, `SccMachine.voice(i).wave`, `HucMachine.lfoMode`,
  `PokeyMachine.pokey.audctl`, `Opl2Machine.opl2.write(reg, value)` (and
  `Opl2Instrument.fromSbi`), `PaulaMachine.setSample` / `ledFilter`,
  `SnesMachine.setInstrument` / `dsp` (echo, FIR, noise).
* Samples: `PaulaSample.fromFloat(pcm, loopStart:, loopLength:,
  samplesPerCycle:)` and `BrrSample.encode(int16Pcm, loopStart:)` (BRR
  loops start on 16-sample blocks; the encoder simulates the decoder
  exactly to choose each block's filter and shift).
* `ChipInfo` also lists `clockHz`, `pitchFormula`, `volumeSteps`,
  `outputFilter` and `sources` for display.
