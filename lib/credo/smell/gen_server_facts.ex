defmodule Credo.Smell.GenServerFacts do
  @moduledoc """
  Shared facts about GenServer modules for *Code Organization by Process*:
  callbacks, runtime properties and side effects.
  """

  alias Credo.Smell.AST

  @doc "`true` if the module body has `use GenServer`."
  def gen_server?(module_node) do
    AST.any?(module_node, &match?({:use, _, [{:__aliases__, _, [:GenServer]} | _]}, &1))
  end

  @doc "Clauses of a callback (`handle_call`, ...) defined in the module."
  def clauses(module_node, name) do
    module_node
    |> AST.collect(fn n, _ -> AST.def?(n, [:def]) and AST.def_name(n) == name end)
    |> Enum.map(fn {d, _} -> d end)
  end

  @runtime_callbacks [:handle_info, :handle_continue, :terminate, :code_change]

  @doc """
  `true` if the module uses a runtime property of processes: `handle_info`,
  `handle_continue`, `terminate`, timers (`Process.send_after`, `:timer.*`),
  monitors, `trap_exit`, or `{:continue, _}`/timeouts returned from `init`.
  """
  def runtime_property?(module_node) do
    Enum.any?(@runtime_callbacks, &(clauses(module_node, &1) != [])) or
      AST.any?(module_node, fn n ->
        case AST.remote_call(n) do
          {[:Process], fun, _} when fun in [:send_after, :monitor, :flag, :link] -> true
          {[:timer], _, _} -> true
          {[:Process], :sleep, _} -> true
          _ -> false
        end
      end)
  end

  @effect_mods [
    [:IO],
    [:File],
    [:Logger],
    [:GenServer],
    [:Agent],
    [:Task],
    [:ets],
    [:dets],
    [:Process],
    [:Port],
    [:System]
  ]

  @doc "`true` if `ast` has a side effect: I/O, `send`, ETS, a `*Repo`, another process."
  def side_effect?(ast) do
    AST.any?(ast, fn n ->
      match?({:send, _, [_, _]}, n) or
        case AST.remote_call(n) do
          {mod, _, _} -> mod in @effect_mods or repo?(mod) or http?(mod)
          nil -> false
        end
    end)
  end

  defp repo?(mod), do: mod |> List.last() |> Atom.to_string() |> String.ends_with?("Repo")
  defp http?(mod), do: List.first(mod) in [:HTTPoison, :Tesla, :Req, :Finch, :Mint, :httpc]

  @doc "Name of the state parameter of a callback clause (`nil` when it is `_` or a pattern)."
  def state_var(clause) do
    case List.last(AST.def_params(clause)) do
      {:=, _, [a, b]} -> if(AST.var?(a), do: a, else: b) |> name()
      p -> name(p)
    end
  end

  defp name(p), do: if(AST.var?(p) and not AST.underscore_var?(p), do: AST.var_name(p), else: nil)
end
