# mkit Global Roadmap

This document tracks planned refactoring, bug fixes, and cleanup for `mkit`, separated into **profiles migration**, **core changes**, **module/profile bugs**, **Docker/testing**, and **legacy/CI cleanup**.

---

## Phase 1: Profiles Migration (First Step) — Completed

Finish migrating profiles out of the monolithic `mkit.profiles.sh` into `profiles/<name>/main.sh`.

- [x] **Reconcile drift between `mkit.profiles.sh` and `profiles/*/main.sh`** (all 46 profiles synced to `mkit.profiles.sh` as source of truth):
  - `profiles/postgres/main.sh` updated to `openssl1_1`.
  - `profiles/shared/main.sh` updated to `bison` then `cmake`.
- [x] **Implement on-demand profile loader in core** (`mkit.lib.sh` / `mkit.sh`):
  - Added `have_profile` and `use_profile <name>` (with missing-profile and circular-dependency checks).
  - Updated all 13 inter-profile calls (`default`, `bind`, `git`, `gpaw`, `iftop`, `opengl`, `openscad`, `openvpn`, `proj`, `shared`, `timescaledb`, `uwsgi`, `varnish`) to `use_profile`.
- [x] **Fail fast on unknown profile names** in `mkit.sh` before downloading `srcget`.
- [x] **Remove `mkit.profiles.sh`** once wired and verified.
- [x] **Update packaging & docs referencing `mkit.profiles.sh`**:
  - `Makefile` (`build-base` target copies `profiles/` alongside `modules/`).
  - `Dockerfile.base` (`COPY profiles profiles/`).
  - `README.md` (updated to document `profiles/<name>/main.sh` and `use_profile`).

---

## Phase 2: Core Changes (`mkit.sh`, `mkit.lib.sh`, `mkit.build.sh`, `mkit.config.sh`)

### 2.1 Core Bug Fixes
- [ ] **Fix `BASE_LDFLAGS` preservation** (`mkit.build.sh:291-298`): assigns `"$CFLAGS"` right after `unset CFLAGS` instead of `"$LDFLAGS"`.
- [ ] **Fix `dont_download` vs. `need_to_download` hook mismatch** (`mkit.lib.sh:81` vs. `mkit.build.sh:381`): align hook name and fix control flow so skipping uncompress does not trigger `|| return $?` and abort `run_build`.
- [ ] **Fix `build_raw_lite` Makefile lookup** (`mkit.build.sh:546-553`): `$dir` is never set in `build_raw_lite`, and `$makedir` remains non-empty after a failed loop so `[ -z "$makedir" ]` never triggers.
- [ ] **Fix `make_options` / `install_options` lookup & usage** (`mkit.build.sh:210, 472, 490-491`): read options using local `$id` instead of outer loop `$pkg`, and actually pass `$install_options` to `make install`.
- [ ] **Fix `do_uncompress` error message** (`mkit.lib.sh:286`): `$fn_$id` expands `$fn_` (empty); should reference `${fn}` / `$id`.
- [ ] **Fix or remove `getPerlVersions` / `test_perl_automake`** (`mkit.lib.sh:7-45, 337-351`): `type ${perlBin} 2>/dev/null && return $?` has inverted logic and neither function is currently called.
- [ ] **Fix `build_sanity_gnuconf` variable leak** (`mkit.build.sh:114, 117`): uses caller's `$dir` instead of `$1`.
- [ ] **Fix redundant `prepare_build` calls** (`mkit.build.sh:450-470, 624-634`): `build_raw_core` and `build_perlmodule` symlink the source tree into `$pkgbuilddir` and then immediately `cd "$dir"` to build in-tree anyway.
- [ ] **Keep `srcget` inside `$WORKDIR`** (`mkit.lib.sh:48-57`): `mkit.sh` sets `SRCGET="${WORKDIR}/srcget"`, but `get_srcget` downloads and extracts into `$PWD`, cluttering the repo root; also avoid re-downloading if already present and consider verifying a checksum.

### 2.2 Core Shell-Safety, Portability & Maintainability
- [ ] **Use `bash` instead of `$SHELL`** in `hook()` (`mkit.lib.sh:386`) and `prepare_build()` (`mkit.build.sh:30`), since `$SHELL` reflects the user's login shell (e.g., `zsh`, `fish`, `/sbin/nologin`).
- [ ] **Preserve quoting in CLI argument parsing** (`mkit.sh:98-116, 132`): pass `"$@"` instead of `$*` and quote `export "$arg"` so values with spaces (e.g. `CFLAGS="-O2 -g"`) work. Normalize arbitrary relative prefix paths, not only `./`-prefixed ones.
- [ ] **Reduce `eval` / dynamic global variables**: replace `eval "fn_${pkg}=..."`, `srcdir_${id}`, `options_${pkg}`, etc. with safer helpers (or Bash 4+ associative arrays if Bash 3.2 macOS compatibility is not required) and quote file paths consistently.
- [ ] **Deduplicate `download()` logic** (`mkit.lib.sh:72-170`): `RUNTIME_LIST` and `BUILDTIME_LIST` duplicate custom-download / `get_source` handling (and `RUNTIME_LIST` double-prints on custom downloads).
- [ ] **Replace fragile `&& { ... } || { ... }` chains** with `if`/`else` in critical spots (e.g. `have_hook global need_to_build && ... || continue` in `mkit.build.sh:378, 399`).
- [ ] **Replace raw ESC control byte** in `mkit.config.sh:13` with `$'\033'` (or `tput` when stdout is a TTY).
- [ ] **Replace `hook()` stray `shift`** (`mkit.lib.sh:379-380`) and pass hook arguments via `"$@"` to preserve whitespace.

---

## Phase 3: Module & Profile Bugs (`modules/*`, `profiles/*`)

### 3.1 Concrete Module Bugs
- [ ] **GCC language option parsing inverted** (`modules/gcc6/build.sh:10`, `modules/gcc7/build.sh:10`, `modules/gcc11/build.sh:10`): `[ "${arg/=/}" != "${arg}" ]` checks for args *containing* `=` instead of *not* containing `=`, breaking `profile_gccgo7`'s `add_options gcc7 go`.
- [ ] **Over-broad `.a` deletion in `python3`** (`modules/python3/build.sh:22`): `find $prefix -type f -name '*\.a' | xargs rm` deletes *all* static libraries in `$prefix` (not just Python's) and fails if none exist.

### 3.2 Module & Profile Portability / Side-Effect Issues
- [ ] **Remove `apk add` side effect from `varnish` profile** (`profiles/varnish/main.sh` / `mkit.profiles.sh:225-228`): installing OS packages directly during profile evaluation assumes root on Alpine; move to a pre-check/warning or build hook.
- [ ] **Portable CPU core detection in `opengl` profile** (`profiles/opengl/main.sh`): `egrep -c '^processor' /proc/cpuinfo` is Linux-only and triggers `egrep` deprecation warnings; replace with a core helper (e.g., `nproc` / `sysctl -n hw.ncpu`).
- [ ] **Portable `sed -i` in `uwsgi` and `varnish`** (`modules/uwsgi/build.sh:9`, `modules/varnish/hooks/after_download.sh:12`): GNU `sed -i -e` fails on BSD/macOS `sed`.

### 3.3 Missing & Orphan Modules Audit
- [ ] **Resolve profiles referencing nonexistent modules**:
  - `blender` references `python` (modules are `python2` / `python3`).
  - `openscad` references `cgal` and `openscad` (missing from `modules/`).
  - `slcp` references `slcp` (missing from `modules/`).
- [ ] **Audit orphan modules** not referenced by any profile (`ase`, `libbsd`, `libressl`, `linuxpam`, `pkgconfig`, `scalapack`): decide whether to keep as reusable building blocks, wire into profiles, or archive/remove.

---

## Phase 4: Docker, Packaging & Testing

- [ ] **Fix backwards `lib64` symlink** in `Dockerfile:21` (`ln -s ${INSTALLDIR}/lib64 ${INSTALLDIR}/lib` creates `lib/lib64` instead of aliasing `lib64 -> lib`).
- [ ] **Modernize profile smoke tests**:
  - `docker.sh` currently hardcodes `python3.10`, `libcrypto.so.1.0.0`, and profile-specific `main_tests_default` / `main_tests_uwsgi` functions.
  - Once `profiles/<name>/` exists (Phase 1), migrate per-profile smoke tests into `profiles/<name>/test.sh` and discover them automatically.
- [ ] **Fix hardcoded Python version detection** in tests (use `$prefix/bin/python3` instead of pinning `python3.10` / `python3.8`).

---

## Phase 5: Legacy & CI Cleanup

### Proposed Layout
Separate genuinely reusable utilities from Travis-specific legacy scripts:

- **Keep as reusable tooling (e.g., `scripts/use-tmpfs.sh` or repo root):**
  - `use-tmpfs.sh` is **not** Travis-specific—running Docker's `DockerRootDir` (or mounting `$WORKDIR` / `$BUILDDIR`) on `tmpfs` gives major speedups for large multi-file builds on any Linux CI runner (GitHub Actions, GitLab CI, self-hosted runners, or local Linux hosts). Worth keeping active and optionally extending to support a standalone `mkit_workdir` tmpfs mount.
- **Move Travis-era files to `legacy/`** (with a short `legacy/README.md` noting their original role):
  - `.travis.yml` — **strip/redact the plaintext Slack token on line 3 first** (and note the stale `./travis-tmpfs.sh` reference).
  - `mkit-wrapper.sh` — Travis CI orchestrator (has minor bugs in `docker_push` and top-level `return` if ever revived).
  - `run-workflow.sh` — non-Docker Travis test wrapper (hardcoded to `python3.8` and `default` profile).
