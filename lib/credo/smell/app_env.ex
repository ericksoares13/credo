defmodule Credo.Smell.AppEnv do
  @moduledoc """
  Shared facts about reads of the application environment
  (`Application.fetch_env!/2`, `fetch_env/2`, `get_env/2,3`, `get_all_env/1`).
  `Application.compile_env/2,3` is the recommended form and is not a read here.
  """

  alias Credo.Smell.AST

  @group_funs [:fetch_env!, :fetch_env, :get_env]
  @all_funs @group_funs ++ [:get_all_env]

  @doc "`true` for a read of the application environment (`funs` defaults to all)."
  def read?(node, funs \\ @all_funs), do: AST.remote_call?(node, [:Application], funs)

  def group_funs, do: @group_funs

  @doc "Every read in `ast`, as `{node, ancestors}` (ancestors relative to `ast`)."
  def reads(ast, funs \\ @all_funs), do: AST.collect(ast, fn node, _ -> read?(node, funs) end)

  @doc "The application atom of a read (`nil` when it is not a literal atom)."
  def app({{:., _, _}, _, [app | _]}) when is_atom(app), do: app
  def app(_), do: nil
end
