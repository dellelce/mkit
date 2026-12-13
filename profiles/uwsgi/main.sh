profile_uwsgi()
{
  add_options pcre "--enable-jit"

  add_run_dep pcre
  use_profile python || return $?
  add_run_dep uwsgi
  return $?
}
