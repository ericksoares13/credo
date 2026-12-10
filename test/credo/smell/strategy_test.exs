defmodule Credo.Smell.StrategyTest do
  use Credo.Test.Case

  import Credo.Smell.Strategy
  alias Credo.Smell.{Strategy, Unit}

  alias Credo.Smell.Metric.{
    CyclomaticComplexity,
    ElseClauseCount,
    ElseShapeCount,
    LinesOfCode,
    MaxBranchArms
  }

  alias Credo.Smell.Predicate.LogicInElseBody

  defmodule Five do
    use Credo.Smell.Metric,
      key: :five,
      acronym: "FIVE",
      name: "Five",
      origin: :new,
      granularity: :any

    @impl true
    def compute(_unit), do: 5
  end

  defmodule Yes do
    use Credo.Smell.Predicate,
      key: :yes,
      acronym: "YES",
      name: "Yes",
      origin: :new,
      granularity: :any

    @impl true
    def compute(_unit), do: true
  end

  test "renders the review's notation" do
    cb =
      all([
        metric(LinesOfCode, :>=, :high),
        metric(CyclomaticComplexity, :>=, :high),
        metric(MaxBranchArms, :>=, :mid)
      ])

    cewc =
      any([
        metric(ElseClauseCount, :>=, :high),
        all([metric(ElseShapeCount, :>=, :mid), pred(LogicInElseBody)])
      ])

    assert Strategy.to_string(cb) == "LOC ≥ HIGH ∧ CC ≥ HIGH ∧ MBA ≥ MID"
    assert Strategy.to_string(cewc) == "CEC ≥ HIGH ∨ (NES ≥ MID ∧ LEB)"

    assert Strategy.to_string(any([pred(Yes), all([pred(Yes), negate(pred(Yes))])])) ==
             "YES ∨ (YES ∧ ¬YES)"
  end

  test "resolves symbolic thresholds and reports every value" do
    unit = %Unit{}

    assert {true, %{Five => 5, Yes => true}} =
             Strategy.evaluate(all([metric(Five, :>=, :high), pred(Yes)]), unit, five: [high: 5])

    assert {false, _} = Strategy.evaluate(metric(Five, :>=, :high), unit, five: [high: 6])
    assert {true, _} = Strategy.evaluate(metric(Five, :<=, 5), unit, [])
    assert {false, _} = Strategy.evaluate(negate(pred(Yes)), unit, [])
  end

  test "raises a clear error for a missing threshold" do
    assert_raise ArgumentError, ~r/no mid threshold configured for metric FIVE/, fn ->
      Strategy.evaluate(metric(Five, :>=, :mid), %Unit{}, five: [high: 1])
    end
  end

  test "the check merges threshold params over its defaults" do
    check = Credo.Check.Smell.LowLevel.ComplexBranching
    t = Credo.Smell.Check.thresholds(check, thresholds: [loc: [high: 10]])
    assert t[:loc] == [high: 10]
    assert t[:cc] == [high: 8]
  end
end
