profile_openscad()
{
  use_profile opengl || return $?
  add_run_dep glew
  add_run_dep opencsg
  add_run_dep cgal
  add_run_dep openscad
}
