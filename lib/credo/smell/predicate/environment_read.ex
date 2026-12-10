defmodule Credo.Smell.Predicate.EnvironmentRead do
  @moduledoc """
  **ENV – ENVironment read** (group).

  The unit is (or contains) a read of the application environment:
  `Application.fetch_env!/2`, `fetch_env/2`, `get_env/2,3` or `get_all_env/1`.
  `Application.compile_env/2,3` is accepted, as the catalog recommends it.
  """
  use Credo.Smell.Predicate,
    key: :env,
    acronym: "ENV",
    name: "ENVironment read",
    origin: :group,
    granularity: :call

  alias Credo.Smell.{AppEnv, AST}

  @impl true
  def compute(unit), do: AppEnv.read?(unit.node) or AST.any?(unit.node, &AppEnv.read?/1)
end
