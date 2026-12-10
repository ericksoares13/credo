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
  defp values(code, check, strategy) do
    code
    |> to_source_file()
    |> Credo.Smell.Check.analyze(check, [], strategy)
    |> Enum.map(& &1.values)
  end

  defp one(code, check, strategy) do
    [v] = values(code, check, strategy)
    v
  end

  describe "Complex Branching measures" do
    test "MBA is the largest number of arms of one branching structure" do
      code = ~S'''
      def handle(response) do
        case response do
          {:ok, %{status: 200, body: body}} -> {:ok, body}
          {:ok, %{status: 404}} -> {:error, :not_found}
          {:error, reason} -> {:error, reason}
          _ -> :error
        end

        cond do
          a -> 1
          true -> 2
        end
      end
      '''

      assert one(code, ComplexBranching, :refined)[Metric.MaxBranchArms] == 4
    end

    test "MBA counts the else of a with and is 0 without branching" do
      code =
        "def f(x) do\n with {:ok, a} <- g(x) do\n a\n else\n :error -> 1\n {:error, _} -> 2\n end\nend"

      assert one(code, ComplexBranching, :refined)[Metric.MaxBranchArms] == 2
      assert one("def f(x), do: x + 1", ComplexBranching, :refined)[Metric.MaxBranchArms] == 0
    end

    test "CC is Credo's CyclomaticComplexity" do
      code = "def f(x) do\n if x, do: 1, else: 2\n case x do\n 1 -> :a\n 2 -> :b\n end\nend"
      # def +1, if +1, case with 2 clauses +2
      assert one(code, ComplexBranching, :base)[Metric.CyclomaticComplexity] == 4
    end
  end

  describe "Complex else Clauses in with measures" do
    test "CEC, NES (catch-all ignored) and LEB on the catalog example" do
      code = ~S'''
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

      v = one(code, ComplexElseClausesInWith, :refined)
      assert v[Metric.ElseClauseCount] == 3
      assert v[Metric.ElseShapeCount] == 2
      assert v[Predicate.LogicInElseBody] == false
    end

    test "NES groups tagged tuples by their tag" do
      code = ~S'''
      with {:ok, a} <- f(), {:ok, b} <- g(a) do
        b
      else
        {:error, :not_found} -> 1
        {:error, :timeout} -> 2
        {:error, reason} -> reason
      end
      '''

      assert one(code, ComplexElseClausesInWith, :refined)[Metric.ElseShapeCount] == 1
    end
  end

  describe "Dynamic Atom Creation measures" do
    defp atom_values(code), do: values(code, DynamicAtomCreation, :refined)

    test "ATC sees the pipe form, captures and interpolated atoms" do
      assert [%{Predicate.AtomCreationCall => true}] =
               atom_values("def f(id), do: id |> String.to_atom()")

      assert [%{Predicate.AtomCreationCall => true}] =
               atom_values("def f(l), do: Enum.map(l, &String.to_atom/1)")

      assert [%{Predicate.AtomCreationCall => true}] =
               atom_values(~S'def f(id), do: :"user_#{id}"')

      assert [%{Predicate.AtomCreationCall => false}] =
               atom_values(~S'def f, do: String.to_atom("fixed")')
    end

    test "ACF keeps only explicit conversion functions" do
      assert [%{Predicate.AtomConversionFunction => true}] =
               atom_values("def f(x), do: List.to_atom(x)")

      assert [%{Predicate.AtomConversionFunction => false}] =
               atom_values(~S'def f(id), do: :"user_#{id}"')

      assert [%{Predicate.AtomConversionFunction => false}] =
               atom_values("def f(b), do: Jason.decode(b, keys: :atoms)")
    end

    test "BND: literals, attributes, in-guards and values derived from existing atoms" do
      assert [%{Predicate.BoundedInput => true}] =
               atom_values(~S'def f, do: String.to_atom("#{@prefix}_id")')

      assert [%{Predicate.BoundedInput => true}] =
               atom_values("def f(k) when k in ~w(a b), do: String.to_atom(k)")

      assert [%{Predicate.BoundedInput => true}] =
               atom_values("def f(k) when k in @kinds, do: String.to_atom(k)")

      assert [%{Predicate.BoundedInput => true}] =
               atom_values("def f(m), do: m |> Module.split() |> List.last() |> String.to_atom()")

      assert [%{Predicate.BoundedInput => false}] = atom_values("def f(k), do: String.to_atom(k)")
    end
  end

  describe "Unnecessary Macros measures" do
    defp macro(code), do: one("defmodule M do\n" <> code <> "\nend", UnnecessaryMacros, :refined)

    test "VAL: the catalog example uses its arguments as values" do
      assert macro("defmacro sum(v1, v2) do\n quote do\n unquote(v1) + unquote(v2)\n end\n end")[
               Predicate.ValuePositionArguments
             ]
    end

    test "VAL is false for an argument in name position or not unquoted" do
      refute macro("defmacro m(n), do: quote(do: def(unquote(n)(), do: 1))")[
               Predicate.ValuePositionArguments
             ]

      refute macro("defmacro m(a), do: Macro.to_string(a)")[Predicate.ValuePositionArguments]
    end

    test "GEN counts definitions and attribute definitions, not attribute reads" do
      assert macro("defmacro m(a), do: quote(do: import(unquote(a)))")[
               Predicate.GeneratesDefinitions
             ]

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
