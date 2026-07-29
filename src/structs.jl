abstract type AbstractTable <: WiNDCtable end

domain(data::AbstractTable) = [:row, :col, :state]
WiNDCContainer.base_table(data::AbstractTable) = data.data
sets(data::AbstractTable) = data.sets
elements(data::AbstractTable) = data.elements

struct SimpleTable <: AbstractTable
    data::DataFrame
    sets::DataFrame
    elements::DataFrame
end


function commodity_output(
        data::AbstractTable;
        column::Symbol = :value, 
        output::Symbol = :value,
    )
    return table(data, :Intermediate_Supply, :Import) |>
        x -> groupby(x, [:row, :state]) |>
        x -> combine(x, column => sum => output) 
end


function local_demand_percent(
        data::AbstractTable;
        column::Symbol = :value,
        output::Symbol = :value,
    )
    return innerjoin(
        commodity_output(data, column = column, output = :co),
        table(data, :Export, :Import) |> 
            x -> select(x, :row, :state, :parameter, column) |>
            x -> unstack(x, :parameter, column),
        on = [:row, :state],
    ) |>
    x -> groupby(x, [:row]) |>
    x -> combine(x,
        :state => identity => :state,
        [:co, :export, :import] => ((c,ex,im) -> ((c.+ex.+im)./(sum(c.+ex.+im)))) => output
    )
end

function local_supply_percent(
        data::AbstractTable;
        column::Symbol = :value, 
        output::Symbol = :value,
    )

    return innerjoin(
        commodity_output(data, column = column, output = :co),
        table(data, :Export) |> x -> select(x, :row, :state, column=>:ex) ,
        on = [:row, :state],
    ) |> 
    x -> groupby(x, [:row]) |>
    x -> combine(x,
        [:co, :ex] => ((c,v) -> (sum(c.+v) / sum(c))) => output
    )
end


abstract type AbstractRegionalTradeTable <: AbstractTable end

domain(data::AbstractRegionalTradeTable) = [:row, :origin, :destination]
WiNDCContainer.base_table(data::AbstractRegionalTradeTable) = data.data
sets(data::AbstractRegionalTradeTable) = data.sets
elements(data::AbstractRegionalTradeTable) = data.elements

struct RegionalTradeTable <: AbstractRegionalTradeTable
    data::DataFrame
    sets::DataFrame
    elements::DataFrame
    RegionalTradeTable(data::DataFrame, sets::DataFrame, elements::DataFrame) = new(data, sets, elements)
    function RegionalTradeTable(X::AbstractTable, trade::DataFrame)
        NREF = national_reference(X)
        MREF = import_reference(X, trade)
        XREF = export_reference(X, trade, NREF)

        commodities = elements(X, :commodity) |> x -> x[!,:name]

        return new(
            vcat(NREF, MREF, XREF),
            DataFrame([
                (name = :Intra_National, description = "Intra-National Trade", domain = :parameter),
                (name = :Import, description = "Imports", domain = :parameter),
                (name = :Export, description = "Exports", domain = :parameter),
                (name = :commodity, description = "Commodity", domain = :row),
                (name = :origin, description = "Origin Country/State", domain = :origin),
                (name = :destination, description = "Destination Country/State", domain = :destination),
                (name = :state, description = "States", domain = :origin),
                (name = :country, description = "Countries", domain = :origin),
            ]),
            DataFrame([
                (name = :intra_national, description = "Intra-National Trade", set = :Intra_National),
                (name = :import, description = "Imports", set = :Import),
                (name = :export, description = "Exports", set = :Export),
                vec([(name = g, description = "Commodity $g", set = :commodity) for g in commodities])...,
                vec([(name = Symbol("state", i), description = "State $i", set = s) for i in 1:3, s in [:origin, :destination, :state]])...,
                vec([(name = Symbol("country", i), description = "Country $i", set = s) for i in 1:3, s in [:origin, :destination, :country]])...

            ]),
         #   regularity_check = true
        )
    end
end

function national_reference(X::AbstractTable)

    return  innerjoin(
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
        ) |>
        x -> transform(x,
            :value => ByRow(v -> :intra_national) => :parameter
        )  
end

function import_reference(X::AbstractTable, trade)
    return innerjoin(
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
end


function export_reference(X::AbstractTable, trade::DataFrame, NREF::DataFrame)
    return innerjoin(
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
            [:value, :export_share] => ByRow((a,b) -> -a*b) => :computed_export,
            :row => ByRow(y->:export) => :parameter
        ) |>
        x -> select(x, :row, :origin, :destination, :parameter, :computed_export => :value)

end


function reference_absorption(X::AbstractRegionalTradeTable; column::Symbol = :value, output::Symbol = :value)
    return table(X, :Intra_National, :Import) |>
        x -> groupby(x, [:row, :destination]) |>
        x -> combine(x, column => sum => output) |>
        x -> transform(x,
            :destination => ByRow(y -> (y, :reference_absorption)) => [:origin, :parameter]
        ) 
end

function reference_production(X::AbstractRegionalTradeTable; column::Symbol = :value, output::Symbol = :value)
    return table(X, :Intra_National, :Export) |>
        x -> groupby(x, [:row, :origin]) |>
        x -> combine(x, column => sum => output) |>
        x -> transform(x,
            :origin => ByRow(y -> (y, :reference_production)) => [:destination, :parameter]
        )

end


