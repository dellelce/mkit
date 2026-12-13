profile_gpaw()
{
  use_profile python || return $?

  add_run_dep libxc
  add_run_dep lapack
  add_run_dep openblas
  add_run_dep gpaw
}
