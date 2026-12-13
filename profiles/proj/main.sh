profile_proj()
{
  use_profile curl || return $?
  add_run_dep sqlite3
  add_run_dep libtiff
  add_run_dep proj
}
