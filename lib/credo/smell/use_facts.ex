defmodule Credo.Smell.UseFacts do
  @moduledoc """
  Shared facts for *"Use" Instead of "Import"*: `use` directives, the
  `__using__/1` they resolve to in the project, and what that macro injects.
  """

  alias Credo.Smell.{AST, MacroFacts}

  @doc "Alias parts of a `use` directive (`use Billing.Helpers` → `[:Billing, :Helpers]`)."
  def used_module({:use, _, [{:__aliases__, _, parts} | _]}) do
    if Enum.all?(parts, &is_atom/1), do: parts, else: nil
  end

  def used_module(_), do: nil

  @doc """
  Resolves written alias parts against a map of module name → `__using__`
  node, matching by suffix (`Helpers` matches `Billing.Helpers`) as an
  approximation of `alias` resolution. Returns `{module, using_node}` or `nil`.
  """
  def resolve(parts, usings) do
    Enum.find(usings, fn {full, _} -> parts != [] and List.ends_with?(full, parts) end)
  end

  @doc "Code inside the `quote` blocks of a `__using__` macro."
  def quoted(using), do: using |> MacroFacts.quotes() |> Enum.map(fn {_, _, block} -> block end)

  @doc "`true` if some node of the quoted code satisfies `pred`."
  def quotes_any?(using, pred), do: using |> quoted() |> Enum.any?(&AST.any?(&1, pred))
end
