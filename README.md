# scenic

A from-source declarative Linux distribution written in disciplined C99.

## Build

    make
    sudo ./scn validate
    sudo ./scn switch

Packages register themselves through the `pkgs_registry` linker section,
so there is no separate registry step.

Nix users can build with `nix build .#scn` (glibc) or `nix build .#scn-musl`
(musl). Build output is kept separate per libc.

## design choices (subject to change)

- **no daemon.** Single-user model. `scn switch` runs as root, does its
  work, exits. No persistent process, no IPC, no socket protocol.
- **no custom config DSL for v0.1.** The user's config is plain C against
  the schema. A translator to a friendlier syntax can be added later
  without changing the core.
- **content-addressed store.** `/scn/store/<hash>-<name>-<version>/`.
  The hash includes the pkg's deps' store paths transitively, so any
  change in any dep reshuffles every dependent.
- **generations are immutable; rollback is symlink swap.** The previous
  generation always remains bootable until garbage-collected.

## status

`scn switch` does not activate anything yet: `activate()` and the sandbox
are still stubs that return `ENOSYS`. The init system is not chosen yet.
