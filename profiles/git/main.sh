profile_git()
{
  use_profile gnubuild || return $?
  add_run_dep zlib
  add_run_dep git

  return $?
}
