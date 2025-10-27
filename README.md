# ZMB - Zig Minecraft Bot or Zen's Minecraft Bot

This is a Zig implementation of a Minecraft bot for version 1.21 (Protocol 767).

## Building and Running

### Prerequisites

- [Zig Programming Language](https://ziglang.org/download/) version 0.15.2
- [Miniz](https://github.com/richgel999/miniz) library - Used for compression support

### Steps

```bash
zig build

./<executable name> <server> <port> <username>
```

Example:

```bash
./zmb localhost 25565 ZMB
```

**Or** Building and Running with Zig Build System:

```bash
zig build run -- <server> <port> <username>
```

## Current Limitations

- **Offline mode only** - No authentication support yet
- **Minimal play functionality**
- **No chunk parsing** - Player spawns but doesn't load world data

## Protocol Reference

This implementation follows Minecraft Protocol 767 (version 1.21).

- See: https://minecraft.wiki/w/Java_Edition_protocol

## TODO's

- [ ] Add encryption support
- [x] Implement compression
- [ ] Add chunk parsing and world loading
- [ ] Movement and entity handling
- [ ] Configuration file support
