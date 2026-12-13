profile_shared()
{
  use_profile gnudev || return $?
  use_profile python || return $?
  use_profile git || return $?

  add_run_dep bison
  add_run_dep cmake
}
