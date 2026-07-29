using gravity_example
using DataFrames

using gravity_example.JuMP
using Ipopt

X = create_data(goods = 1)
trade = create_trade(X)
T = RegionalTradeTable(X, trade)

table(X)

sets(X)
elements(X)


states = elements(X, :state) |> x -> x[!,:name]

domestic = innerjoin(
    table(X, :Intermediate_Supply) |>
        x -> groupby(x, [:row, :state]) |>
        x -> combine(x, :value => sum => :out_supply) |>
        x -> rename(x, :state => :origin),
    table(X, :Intermediate_Supply) |>
        x -> groupby(x, [:row, :state]) |>
        x -> combine(x, :value => sum => :in_supply) |>
        x -> rename(x, :state => :destination),
    on = [:row],
) |>
x -> groupby(x, [:row, :origin]) |>
x -> combine(x,
    :destination => identity => :destination,
    [:in_supply, :out_supply] => ((d,y) -> y.*d/sum(d)) => :value
)


gravity_example.national_reference(X)


# Compare

table(T, :Intra_National)
domestic

# Notice these are the same
domestic |>
    x -> groupby(x, [:row, :origin]) |>
    x -> combine(x,
        :value => sum => :value
    )





table(X, :Intermediate_Supply) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :supply) |>
    x -> rename(x, :state => :origin)

# But these are now the same
domestic |>
    x -> groupby(x, [:row, :destination]) |>
    x -> combine(x,
        :value => sum => :value
    )
table(X, :Intermediate_Demand, :Export, :Import) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :demand) |>
    x -> rename(x, :state => :destination)


### Imports

MREF = innerjoin(
    table(X,:Import) |> x -> select(x, :row, :state => :destination, :value),
    
    trade |>
        x -> subset(x, :flow => ByRow(==(:import))) |>
        x -> groupby(x, :commodity) |>
        x -> combine(x,
            :country => identity => :origin,
            :value => (y -> y./sum(y)) => :import_share
        ),
    on = :row => :commodity
) |>
x -> transform(x, 
    [:value, :import_share] => ByRow(*) => :computed_import,
    :row => ByRow(y->:import) => :parameter
) |>
x -> select(x, :row, :origin, :destination, :parameter, :computed_import => :value)

gravity_example.import_reference(X, trade) |>
    x -> groupby(x, [:row, :destination]) |>
    x -> combine(x, :value => sum => :total_import)


MREF |>
    x -> groupby(x, [:row, :destination]) |>
    x -> combine(x, :value => sum => :total_import)

table(X, :Import) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :total_import)


## Exports

XREF = innerjoin(
    table(X,:Export) |> x -> select(x, :row, :state => :origin, :value),
    trade |>
        x -> subset(x, :flow => ByRow(==(:export))) |>
        x -> groupby(x, :commodity) |>
        x -> combine(x,
            :country => identity => :destination,
            :value => (y -> y./sum(y)) => :export_share
        ),
    on = :row => :commodity
) |>
x -> transform(x,
    [:value, :export_share] => ByRow(*) => :computed_export,
    :row => ByRow(y->:export) => :parameter
) |>
x -> select(x, :row, :origin, :destination, :parameter, :computed_export => :value)


XREF |>
    x -> groupby(x, [:row, :origin]) |>
    x -> combine(x, :value => sum => :total_import)

table(X, :Export) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :total_export)

gravity_example.export_reference(X, trade)