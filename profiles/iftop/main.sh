profile_iftop()
{
  use_profile gnubuild || return $?
  add_build_dep gettext
  add_build_dep flex
  add_run_dep libpcap
  add_run_dep ncurses
  add_run_dep iftop
}
