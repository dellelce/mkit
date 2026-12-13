# TODO: automate build orders & list
profile_default()
{
  use_profile gnubuild || return $?
  use_profile python || return $?
  add_build_dep bison
  add_run_dep expat
  add_run_dep pcre
  add_run_dep apr
  add_run_dep aprutil
  add_run_dep libxml2
  add_run_dep httpd

  [ "$PHP_NEEDED" == "1" ] &&
    {
      add_run_dep php
      add_run_dep suhosin
    }

  add_run_dep python3
  add_run_dep mod_wsgi

  return $?
}
