profile_memgraph()
{
  # Memgraph brings its own libraries (Conan) and compiler (/opt/toolchain-v8):
  # no other mkit module is needed. Linux only: see modules/memgraph/build.sh.
  add_run_dep memgraph
}
