defmodule Credo.Check.Smell.LowLevel.Lot2ChecksTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.LowLevel.{
    AccessingNonExistentMapStructFields,
    AlternativeReturnTypes,
    WorkingWithInvalidData
  }

  describe "AccessingNonExistentMapStructFields" do
    test "reports a map read field by field with dynamic access" do
      ~S'''
      def estimate_cost(route, params) do
        fuel_price = params[:fuel_price_per_liter]
        cargo_kg = params[:cargo_weight_kg]
        route.distance * fuel_price + cargo_kg
      end
      '''
      |> to_source_file()
      |> run_check(AccessingNonExistentMapStructFields)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "does not report a single optional key, a handled nil or Map.get" do
      ~S'''
      def a(opts), do: opts[:timeout]
      def b(config), do: {config[:divisor] || 5000, config[:base] || 0}
      def c(params), do: {Map.get(params, :website), Map.get(params, :description)}
      '''
      |> to_source_file()
      |> run_check(AccessingNonExistentMapStructFields)
      |> refute_issues()
    end
  end

  describe "AlternativeReturnTypes" do
    test "reports an option that changes the shape of the result" do
      ~S'''
      def fetch(product_id, opts \\ []) when is_list(opts) do
        aggregate = Keyword.get(opts, :aggregate, :none)
        entries = Repo.all(query(product_id))

        case aggregate do
          :none -> entries
          :total -> Enum.sum(Enum.map(entries, & &1.quantity))
          :by_warehouse -> Enum.group_by(entries, & &1.warehouse_id)
        end
      end
      '''
      |> to_source_file()
      |> run_check(AlternativeReturnTypes)
      |> assert_issue(fn issue -> assert issue.trigger == "fetch" end)
    end

    test "distinguishes :ok from {:ok, value}" do
      ~S'''
      def send(msg, opts \\ []) do
        ack = Keyword.get(opts, :ack, :none)

        case ack do
          :none -> :ok
          :receipt -> {:ok, deliver(msg)}
        end
      end
      '''
      |> to_source_file()
      |> run_check(AlternativeReturnTypes)
      |> assert_issue()
    end

    test "does not report :ok | {:error, _}, status tuples or options that only change how to compute" do
      ~S'''
      def validate(value, rules) when is_list(rules) do
        errors = check(value, rules)
        if errors == [], do: :ok, else: {:error, errors}
      end

      def init(opts) do
        id = Keyword.fetch!(opts, :id)

        case Repo.get(Sub, id) do
          nil -> {:stop, :not_found}
          sub -> {:ok, %{sub: sub}}
        end
      end

      def encode(data, opts \\ []) do
        case Keyword.get(opts, :format, :json) do
          :json -> Jason.encode!(data)
          :xml -> to_xml(data)
        end
      end
      '''
      |> to_source_file()
      |> run_check(AlternativeReturnTypes)
      |> refute_issues()
    end
  end

  describe "WorkingWithInvalidData" do
    test "reports parameters passed unvalidated to type-sensitive code" do
      ~S'''
      def charge(amount, rate) do
        decimal = Decimal.new(amount)
        Decimal.mult(decimal, rate)
      end
      '''
      |> to_source_file()
      |> run_check(WorkingWithInvalidData)
      |> assert_issue()
    end

    test "does not report validated parameters or callbacks" do
      ~S'''
      defmodule M do
        def charge(amount, rate) when is_number(amount) and is_number(rate), do: amount * rate

        @impl true
        def handle_call(msg, from, state), do: Server.reply(from, msg, state)
      end
      '''
      |> to_source_file()
      |> run_check(WorkingWithInvalidData)
      |> refute_issues()
    end
  end
end
