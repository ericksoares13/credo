defmodule Credo.Smell.Measure do
  @moduledoc """
  Behaviour shared by metrics and predicates.

  A **metric** returns a number that is compared with a threshold (`LOW`,
  `MID`, `HIGH`) inside a strategy; a **predicate** returns a boolean computed
  by pattern matching on the AST. Both are measured on a `Credo.Smell.Unit`,
  the piece of code at the strategy's granularity (function clause, `with`
  expression, call, module, `defmacro`, ...).

  Every measure documents where it comes from, following the review document:

    * `:traditional` – classic metric from the literature (LOC, CC, ...)
    * `:group` – already present in the research group's preliminary strategy
    * `:new` – proposed in the review ("Nova — a criar")

  Define one with `use Credo.Smell.Metric` or `use Credo.Smell.Predicate`.
  """

  @type origin :: :traditional | :group | :new
  @type kind :: :metric | :predicate

  @callback key() :: atom()
  @callback acronym() :: String.t()
  @callback name() :: String.t()
  @callback kind() :: kind()
  @callback origin() :: origin()
  @callback granularity() :: atom()
  @callback compute(Credo.Smell.Unit.t()) :: number() | boolean()

  @doc false
  def __define__(opts, kind) do
    quote bind_quoted: [opts: opts, kind: kind] do
      @behaviour Credo.Smell.Measure

      @impl true
      def key, do: Keyword.fetch!(unquote(opts), :key)
      @impl true
      def acronym,
        do: Keyword.get(unquote(opts), :acronym, key() |> Atom.to_string() |> String.upcase())

      @impl true
      def name, do: Keyword.fetch!(unquote(opts), :name)
      @impl true
      def kind, do: unquote(kind)
      @impl true
      def origin, do: Keyword.fetch!(unquote(opts), :origin)
      @impl true
      def granularity, do: Keyword.fetch!(unquote(opts), :granularity)
    end
  end
end

defmodule Credo.Smell.Metric do
  @moduledoc """
  A metric: a number measured on a `Credo.Smell.Unit` and compared with a
  threshold. See `Credo.Smell.Measure`.

      defmodule Credo.Smell.Metric.LinesOfCode do
        use Credo.Smell.Metric,
          key: :loc,
          acronym: "LOC",
          name: "Lines of Code",
          origin: :traditional,
          granularity: :function_clause

        @impl true
        def compute(unit), do: ...
      end
  """
  defmacro __using__(opts), do: Credo.Smell.Measure.__define__(opts, :metric)
end

defmodule Credo.Smell.Predicate do
  @moduledoc """
  A predicate: a boolean computed by pattern matching on the AST of a
  `Credo.Smell.Unit`. See `Credo.Smell.Measure`.
  """
  defmacro __using__(opts), do: Credo.Smell.Measure.__define__(opts, :predicate)
end
