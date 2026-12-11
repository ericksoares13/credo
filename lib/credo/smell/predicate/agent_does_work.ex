defmodule Credo.Smell.Predicate.AgentDoesWork do
  @moduledoc """
  **AWK – Agent Does Work** (new; joins the review's AIO and ALC).

  The function given to `Agent.get/update/get_and_update/cast` does work of
  its own instead of only reading or updating the shared state: it has a side
  effect (I/O, `Logger`, a `*Repo`, another process, HTTP) or calls a module
  outside the standard data modules (`Map`, `Enum`, `List`, `Keyword`,
  `MapSet`, `String`, `Integer`, `Float`, `Kernel`, `Date`, `DateTime`,
  `NaiveDateTime`, `Time`, `System`, `Access`, `Tuple`) – a payment gateway,
  a mailer. The group's rule asked for I/O in the Agent's function (`AIO`).
  """
  use Credo.Smell.Predicate,
    key: :awk,
    acronym: "AWK",
    name: "Agent Does Work",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, GenServerFacts, Unit}

  @data ~w(Map Enum List Keyword MapSet String Integer Float Kernel Date DateTime NaiveDateTime Time System Access Tuple Stream)a

  @impl true
  def compute(unit), do: work?(Unit.get(unit, :agent_fun), true)

  @doc false
  def work?(nil, _), do: false

  def work?(fun, widened?) do
    GenServerFacts.side_effect?(fun) or
      (widened? and
         AST.any?(fun, fn n ->
           case AST.remote_call(n) do
             {[mod | _], _, _} when is_atom(mod) -> mod not in @data and not erlang?(mod)
             _ -> false
           end
         end))
  end

  defp erlang?(mod), do: mod |> Atom.to_string() |> String.match?(~r/^[a-z]/)
end
