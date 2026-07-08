# ROM Compressor

So you've downloaded a motherload of ROMs for your tiny little SD card to put in your underpowered retro-handheld emulator clusterfuck. Your PC is running out of space, you have no idea what you just downloaded, and you are dreading going through them one-by-one. And that brought you here. Lucky you.

This Powershell script will:
- **Unarchive** (7z, zip, rar)
- **Recompress** (chd, gcz)
- **Rename** (to the source archive's name)
...with a single invocation.

And it will do it one-by-one, so we don't need 250 GB of working room.

## Supported Systems

- **PlayStation 1** (PS1) - `.cue/.bin` → `.chd`
- **Dreamcast** - `.cdi` → `.chd`
- **PlayStation 2** (PS2) - `.iso` → `.chd`
- **GameCube** - `.iso/.gcm` → `.gcz`
- **Wii** - `.iso` → `.gcz`

Why CHD and GCZ? Because underpowered Android handhelds, that's why. It's fine. The compression is adequate.

## Requirements

### Required Tools

Place these executables in the same directory as the script, or ensure they're in your system PATH:

- **chdman.exe** - CHD compression/decompression tool
  - Download: https://github.com/umageddon/namDHC/releases
  - For Dreamcast .cdi files, use chdman from MAME 0.138

- **7-Zip** - Archive extraction (7z.exe)
  - Download: https://7-zip.org/download.html
  - Default path: `C:\Program Files\7-Zip\7z.exe`

### System-Specific Tools

- **PS1**: `ECM_Decompressor.exe` - ECM decompression
  - Download: https://www.romhacking.net/utilities/1177/

- **GameCube/Wii**: `DolphinTool.exe` - GCZ compression
  - Download Dolphin: https://dolphin-emu.org/download/
  - Extract `DolphinTool.exe` from the Dolphin installation

## Installation

### Windows

1. Download `rom-compressor.ps1`
2. Download the required tools listed above
3. Place the tool executables in the same directory as the script, or add them to your system PATH
4. Ensure PowerShell execution is allowed: `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser`

### Linux (Nix)

From a clone of this repo:

```bash
./rom-compressor-linux.sh -S wii -D "/path/to/roms"
```

`rom-compressor-linux.sh` enters a `nix develop` shell with **pwsh**, **7z**, **chdman**, **dolphin-tool**, and **wit** (WBFS → ISO). Set `ROM_COMPRESSOR_NONINTERACTIVE=1` to skip missing-tool prompts (the launcher sets this automatically).

Wii **WBFS** files are converted to **ISO** with `wit copy` (Dolphin cannot convert many WBFS images). Paths containing `[brackets]` are supported.

## Usage

### Basic Syntax

```powershell
.\rom-compressor.ps1 -S <system> [-D <directory>] [-R] [-C] [-H]
```

### Parameters

| Parameter | Description | Required |
|-----------|-------------|----------|
| `-S` | System type: `ps1`, `dreamcast`, `ps2`, `gamecube`, `wii` | ✅ Required |
| `-D` | Directory to process (default: current directory) | ❌ Optional |
| `-R` | Recurse into subdirectories | ❌ Optional |
| `-C` | Cleanup: Delete original files/archives after successful conversion | ❌ Optional |
| `-H` | Show help and exit | ❌ Optional |

### Examples

#### Convert PS2 ROMs in current directory
```powershell
.\rom-compressor.ps1 -S ps2
```

#### Convert PS1 ROMs in specific directory with cleanup
```powershell
.\rom-compressor.ps1 -S ps1 -D "C:\ROMs\PS1" -C
```

#### Convert GameCube ROMs recursively with cleanup
```powershell
.\rom-compressor.ps1 -S gamecube -D "C:\ROMs\GameCube" -R -C
```

#### Convert Wii ROMs in specific directory
```powershell
.\rom-compressor.ps1 -S wii -D "C:\ROMs\Wii" -R
```

#### Show help
```powershell
.\rom-compressor.ps1 -H
```

## How It Works

### Processing Flow

1. **Archive Detection**: Finds `.7z`, `.zip`, and `.rar` archives
2. **Sequential Extraction**: Extracts one archive at a time to prevent disk space issues
3. **Content Processing**:
   - Decompresses ECM files (PS1)
   - Converts images to CHD/GCZ format
4. **Cleanup**: Removes extracted directories immediately after processing
5. **Archive Cleanup**: Optionally removes original archives after successful conversion (`-C` flag)

### File Type Handling

| System | Input Files | Output Format | Special Processing |
|--------|-------------|----------------|-------------------|
| PS1 | `.cue/.bin` | `.chd` | ECM decompression |
| Dreamcast | `.cdi` | `.chd` | CDI conversion |
| PS2 | `.iso` | `.chd` | Direct conversion |
| GameCube | `.iso/.gcm` | `.gcz` | LZ4 compression |
| Wii | `.iso` | `.gcz` | LZ4 compression |

### Skip Logic

The script automatically skips files that already have converted outputs:
- If `game.chd` exists, skips `game.cue`/`game.iso`/etc.
- If `game.gcz` exists, skips `game.iso`/`game.gcm`
- If `game.wbfs`, `game.gcz`, `game.rvz`, or `game.wia` exists, skips `game.iso` (Wii)

## Tips & Best Practices

### Space Management
- The script processes archives **one at a time** to minimize disk usage
- Maximum space used = largest archive + its converted output
- Use `-C` flag to automatically clean up successfully converted archives

### Organization
- Place tools in the same directory as the script for portability
- Process different systems separately to avoid tool conflicts
- Use descriptive directory names for different console collections

### Performance
- Process large collections in batches to monitor progress
- SSD storage significantly speeds up extraction and conversion
- Close other disk-intensive applications during conversion

### Troubleshooting
- If tools aren't found, place them in the script directory or add to PATH
- Check the output for specific error messages
- Use smaller test batches first to verify everything works

## Output Example

```
Starting batch conversion for ps2...
Found 25 archives...
Extracting: Game1.7z to C:\ROMs\PS2\Game1
Converting: Game1.iso -> C:\ROMs\PS2\Game1.chd
Cleaned up: C:\ROMs\PS2\Game1
Cleaned up archive: Game1.7z
Extracting: Game2.7z to C:\ROMs\PS2\Game2
...

Succeeded:
Game1.7z extracted
Game1.iso converted
Game2.7z extracted
...

All done.
```

## License

This script is provided as-is for personal use. Please respect the copyrights of the games you own.

## Contributing

Feel free to submit issues or pull requests for improvements!
