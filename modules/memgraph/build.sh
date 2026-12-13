#
# memgraph: graph database (https://github.com/memgraph/memgraph)
#
# Memgraph has no configure/make of its own: its build.sh fetches and builds
# its libraries with Conan 2 and compiles them with Memgraph's clang toolchain.
# What it needs is outside mkit (checked against v3.14.0):
#
#   - Linux, on a distro listed in environment/os of the source (Ubuntu
#     22.04/24.04, Debian 12/13, Fedora, Rocky, CentOS...). macOS is not
#     supported (build in a Linux container or VM), nor is Alpine (musl).
#   - the toolchain in /opt/toolchain-v8 (build.sh uses that path only), from
#     environment/toolchain/v8 in the source or Memgraph's prebuilt archive.
#   - OS packages, installed as root from the unpacked source:
#       ./environment/os/install_deps.sh install TOOLCHAIN_RUN_DEPS
#       ./environment/os/install_deps.sh install MEMGRAPH_BUILD_DEPS
#     build.sh checks them and stops if any is missing.
#   - network access while building (Conan packages) and installing (the
#     install step clones and builds mgconsole).
#   - disk space: Conan keeps its cache (several GB) in ~/.conan2.
#
# The install step writes everything under $prefix: the server and its
# libstdc++ in lib/memgraph, mgconsole in bin, the settings in etc/memgraph,
# and bin/memgraph, a wrapper that keeps data and logs in $prefix/var.
#
# Options are passed on to Memgraph's build.sh, e.g. from the command line:
#   ./mkit.sh profile=memgraph options_memgraph=--no-python /opt/memgraph

build_memgraph()
{
  typeset dir="$srcdir_memgraph"
  typeset toolchain="/opt/toolchain-v8"
  typeset stage="$BUILDDIR/memgraph_stage"
  typeset logFile="" rc=0

  [ "$(uname)" != "Linux" ] && {
    echo "memgraph: builds only on Linux, not $(uname): use a Linux container or VM"
    return 1
  }

  [ ! -x "$toolchain/bin/clang++" ] && {
    echo "memgraph: toolchain not found in $toolchain (see environment/toolchain/v8 in $dir)"
    return 1
  }

  [ ! -x "$dir/build.sh" ] && {
    echo "memgraph: build.sh not found in source directory: $dir"
    return 1
  }

  echo "Building memgraph [${BOLD}$(getbasename memgraph)${RESET}] at $(date)"
  echo
  time_start

  # Read by Memgraph's own scripts:
  #   CI         skip installing pre-commit and black into the user's Python
  #   MG_PYTHON  the system Python, whose headers and libpython the build uses,
  #              not one that mkit may have put first in PATH from $prefix/bin
  export CI=1
  [ -z "$MG_PYTHON" -a -x /usr/bin/python3 ] && export MG_PYTHON=/usr/bin/python3

  echo "Running Memgraph's build.sh (Conan dependencies, then compile: this takes long)..."
  logFile=$(logger_file memgraph_build)
  (
    cd "$dir" &&
      ./build.sh --build-type Release "$@" -DMG_ENABLE_TESTING=OFF
  ) >"$logFile" 2>&1
  rc=$?

  [ $rc -ne 0 ] && {
    tail -50 "$logFile"
    echo "memgraph: build.sh failed with rc = $rc; full log: $logFile"
    return $rc
  }

  # Some install destinations are absolute (/etc/memgraph, /var/lib/memgraph):
  # install into a staging directory, then copy it under $prefix.
  echo "Running install..."
  logFile=$(logger_file memgraph_makeinstall)
  rm -rf "$stage"
  (
    cd "$dir" &&
      . build/generators/conanbuild.sh &&
      DESTDIR="$stage" cmake --install build --prefix /
  ) >"$logFile" 2>&1
  rc=$?

  [ $rc -ne 0 ] && {
    tail -50 "$logFile"
    echo "memgraph: install failed with rc = $rc; full log: $logFile"
    return $rc
  }

  mkdir -p "$prefix/bin" && cp -R "$stage"/. "$prefix"/ || {
    echo "memgraph: failed copying $stage to $prefix"
    return 1
  }

  # every library the server needs must resolve (libstdc++ is in lib/memgraph)
  ldd "$prefix/lib/memgraph/memgraph" | grep 'not found' && {
    echo "memgraph: the server is missing the libraries above"
    return 1
  }

  cat >"$prefix/bin/memgraph" <<'EOF'
#!/bin/sh
# mkit wrapper: run Memgraph with its settings, data and logs under this prefix.
# Arguments are passed on and override the settings file.
p="$(cd "$(dirname "$0")/.." && pwd)"
qm=""
[ -d "$p/lib/memgraph/query_modules" ] &&
  qm="--query-modules-directory=$p/lib/memgraph/query_modules"
mkdir -p "$p/var/lib/memgraph" "$p/var/log/memgraph"
exec "$p/lib/memgraph/memgraph" \
  --flagfile="$p/etc/memgraph/memgraph.conf" \
  --data-directory="$p/var/lib/memgraph" \
  --log-file="$p/var/log/memgraph/memgraph.log" \
  ${qm:+"$qm"} "$@"
EOF
  chmod 755 "$prefix/bin/memgraph"

  time_end
  return 0
}
