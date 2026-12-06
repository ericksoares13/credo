defmodule Credo.Smell.MeasuresTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.LowLevel.{
    ComplexBranching,
    ComplexElseClausesInWith,
    DynamicAtomCreation,
    UnnecessaryMacros
  }

  alias Credo.Smell.Metric
  alias Credo.Smell.Predicate

  # values of the measures of `strategy` for every unit of `code`
  defp values(code, check, strategy, params \\ []) do
    code
    |> to_source_file()
    |> Credo.Smell.Check.analyze(check, params, strategy)
    |> Enum.map(& &1.values)
  end

  defp one(code, check, strategy, params \\ []) do
    [v] = values(code, check, strategy, params)
    v
  end

  describe "Complex Branching measures" do
    @code ~S'''
    defmodule M do
      def handle(response) do
        case response do
          {:ok, %{status: 200, body: body}} ->
            body = decode(body)
            {:ok, body}
          {:ok, %{status: 404}} -> {:error, :not_found}
          {:error, reason} ->
            Logger.error(reason)
            {:error, reason}
          _ -> :error
        end
      end
    end
    '''

    test "MBA, IAR and RDP" do
      v = one(@code, ComplexBranching, :refined)
      assert v[Metric.MaxBranchArms] == 4
      assert v[Metric.InlineArmRatio] == 0.5
      assert v[Predicate.ResultDispatchPattern] == true
    end

    test "CC matches Credo's CyclomaticComplexity by default and :extended adds Elixir constructs" do
      code = ~S'''
      def f(x) do
        with {:ok, a} <- g(x), {:ok, b} <- h(a) do
          receive do
            :a -> 1
            :b -> 2
          end
        else
          _ -> 0
        end
      end
      '''

      assert one(code, ComplexBranching, :base)[Metric.CyclomaticComplexity] == 1
      # +2 steps, +1 else clause, +2 receive clauses
      assert one(code, ComplexBranching, :base, cc_variant: :extended)[
               Metric.CyclomaticComplexity
             ] == 6
    end
  end

  describe "Complex else Clauses in with measures" do
    @code ~S'''
    def open_decoded_file(path) do
      with {:ok, encoded} <- File.read(path),
           {:ok, decoded} <- Base.decode64(encoded) do
        {:ok, String.trim(decoded)}
      else
        {:error, _} -> :badfile
        :error -> :badencoding
        other -> other
      end
    end
    '''

    test "CEC, NFS, NES (catch-all ignored) and LEB" do
      v = one(@code, ComplexElseClausesInWith, :strict)
      assert v[Metric.ElseClauseCount] == 3
      assert v[Metric.FallibleStepCount] == 2
      assert v[Metric.ElseShapeCount] == 2
      assert v[Predicate.LogicInElseBody] == false
    end

    test "NES :coarse groups tagged tuples by tag; :fine also by element kind" do
      code = ~S'''
      with {:ok, a} <- f(), {:ok, b} <- g(a) do
        b
      else
        {:error, :not_found} -> 1
        {:error, :timeout} -> 2
        {:error, reason} -> reason
      end
      '''

      assert one(code, ComplexElseClausesInWith, :strict)[Metric.ElseShapeCount] == 1

      assert one(code, ComplexElseClausesInWith, :strict, nes_shape: :fine)[Metric.ElseShapeCount] ==
               2
    end
  end

  describe "Dynamic Atom Creation measures" do
    defp atc(code), do: values(code, DynamicAtomCreation, :refined)

    test "sees the pipe form, captures and interpolated atoms" do
      assert [%{Predicate.AtomCreationCall => true}] =
               atc("def f(id), do: id |> String.to_atom()")

      assert [%{Predicate.AtomCreationCall => true}] =
               atc("def f(l), do: Enum.map(l, &String.to_atom/1)")

      assert [%{Predicate.AtomCreationCall => true}] = atc(~S'def f(id), do: :"user_#{id}"')

      assert [%{Predicate.AtomCreationCall => true}] =
               atc("def f(b), do: Jason.decode(b, keys: :atoms)")

      assert [] = atc("def f(b), do: Jason.decode(b, keys: :atoms!)")

      assert [%{Predicate.AtomCreationCall => false}] =
               atc(~S'def f, do: String.to_atom("fixed")')
    end

    test "RT is false in a definition head, in a quote and in config files" do
      assert [%{Predicate.RuntimeContext => false}] =
               atc(~S'''
               for name <- ~w(get post) do
                 def unquote(String.to_atom(name))(), do: :ok
               end
               ''')

      assert [%{Predicate.RuntimeContext => false}] =
               atc("defmacro m(x), do: quote(do: String.to_atom(unquote(x)))")

      assert [%{Predicate.RuntimeContext => true}] = atc("def f(x), do: String.to_atom(x)")

      [%{Predicate.RuntimeContext => rt}] =
        "def f(x), do: String.to_atom(x)"
        |> to_source_file("config/runtime.exs")
        |> Credo.Smell.Check.analyze(DynamicAtomCreation, [], :refined)
        |> Enum.map(& &1.values)

      refute rt
    end

    test "BND: literals, attributes, in-guards and values derived from existing atoms" do
      assert [%{Predicate.BoundedInput => true}] =
               atc(~S'def f, do: String.to_atom("#{@prefix}_id")')

      assert [%{Predicate.BoundedInput => true}] =
               atc("def f(k) when k in ~w(a b), do: String.to_atom(k)")

      assert [%{Predicate.BoundedInput => true}] =
               atc("def f(k) when k in @kinds, do: String.to_atom(k)")

      assert [%{Predicate.BoundedInput => true}] =
               atc("def f(m), do: m |> Module.split() |> List.last() |> String.to_atom()")

      assert [%{Predicate.BoundedInput => false}] = atc("def f(k), do: String.to_atom(k)")
    end

    test "EXP is 1 for public parameters, also one defp away" do
      [%{unit: unit}] =
        ~S'''
        defmodule M do
          def run(params), do: convert(params["type"])
          defp convert(type), do: String.to_atom(type)
        end
        '''
        |> to_source_file()
        |> Credo.Smell.Check.analyze(DynamicAtomCreation, [], :core)

      assert Metric.Exposure.compute(unit) == 1
    end
  end

  describe "Unnecessary Macros measures" do
    defp macro(code, strategy \\ :ctx),
      do: one("defmodule M do\n" <> code <> "\nend", UnnecessaryMacros, strategy)

    test "the catalog example: values used once, eagerly" do
      v = macro("defmacro sum(v1, v2) do\n quote do\n unquote(v1) + unquote(v2)\n end\n end")
      assert v[Predicate.QuoteOnly] and v[Predicate.ValuePositionArguments]

      refute v[Predicate.LazyEvaluation] or v[Predicate.CodeManipulation] or
               v[Predicate.GeneratesDefinitions]
    end

    test "LAZY: argument in a branch or on the right of a short-circuit operator" do
      assert macro("defmacro m(c, x), do: quote(do: if(unquote(c), do: unquote(x)))")[
               Predicate.LazyEvaluation
             ]

      assert macro("defmacro m(a, b), do: quote(do: unquote(a) || unquote(b))")[
               Predicate.LazyEvaluation
             ]

      refute macro("defmacro m(a), do: quote(do: case(unquote(a), do: (_ -> 1)))")[
               Predicate.LazyEvaluation
             ]
    end

    test "CMAN: name position, Macro.* and var!" do
      assert macro("defmacro m(n), do: quote(do: def(unquote(n)(), do: 1))")[
               Predicate.CodeManipulation
             ]

      assert macro("defmacro m(a), do: Macro.to_string(a)")[Predicate.CodeManipulation]

      assert macro("defmacro m(a), do: quote(do: var!(x) = unquote(a))")[
               Predicate.CodeManipulation
             ]
    end

    test "GEN counts attribute definitions, not reads" do
      assert macro("defmacro m(a), do: quote(do: @x unquote(a))")[Predicate.GeneratesDefinitions]

      refute macro("defmacro m(a), do: quote(do: unquote(a) * @factor)")[
               Predicate.GeneratesDefinitions
             ]
    end

    test "CTX: an unqualified call resolved in the caller (an imported DSL)" do
      assert macro("defmacro m(n), do: quote(do: field(unquote(n), :string))")[
               Predicate.CallerContextCall
             ]

      refute macro("defmacro m(n), do: quote(do: max(unquote(n), 0))")[
               Predicate.CallerContextCall
             ]

      refute macro("defmacro m(n), do: quote(do: M.helper(unquote(n)))")[
               Predicate.CallerContextCall
             ]
    end
  end
end
