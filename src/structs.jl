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
    return table(data, :Intermediate_Supply) |>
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
    return outerjoin(
        commodity_output(X, output = :co) |>
            x -> rename(x, :state => :origin),
        local_supply_percent(X, output = :domestic),
        local_demand_percent(X, output = :local) |>
            x -> rename(x, :state => :destination),
        on = :row
    ) |>
    x -> transform(x,
        [:co, :domestic, :local] => ByRow((c,d,l) -> c*d*l) => :value,
        :co => ByRow(_ -> :intra_national) => :parameter
    ) |>
    x -> select(x, [:row, :origin, :destination, :parameter, :value]) 
end

function import_reference(X::AbstractTable, trade)
    trade_shares = trade |>
            x -> groupby(x, [:commodity, :flow]) |>
            x -> combine(x,
                :country => identity => :country,
                :value => (v -> v ./ sum(v)) => :trade_share
            )

    return innerjoin(
            table(X, :Import) |> x -> groupby(x, :row) |> x -> combine(x, :value => sum => :total_import),
            local_demand_percent(X, output = :local),
            on = [:row]
        ) |>
        x -> innerjoin(
            x,
            trade_shares |> x -> subset(x, :flow => ByRow(==(:import))),
            on= :row => :commodity
        ) |>
        x -> transform(x,
            [:total_import, :trade_share, :local] => ByRow((im,ts,ld) -> im*ts*ld) => :value,
            :trade_share => ByRow(_ -> :import) => :parameter
        ) |>
        x -> select(x, :row, :country => :origin, :state => :destination, :parameter, :value)
end


function export_reference(X::AbstractTable, trade::DataFrame, NREF::DataFrame)
    trade_shares = trade |>
        x -> groupby(x, [:commodity, :flow]) |>
        x -> combine(x,
            :country => identity => :country,
            :value => (v -> v ./ sum(v)) => :trade_share
        )

    return innerjoin(
            NREF |>
                x -> groupby(x, [:row, :origin]) |>
                x -> combine(x, :value => sum => :nref),
            commodity_output(X, output = :co),
            on = [:row,  :origin => :state]
        ) |>
        x -> innerjoin(
            x,
            trade_shares |> x -> subset(x, :flow => ByRow(==(:export))),
            on= :row => :commodity
        ) |>
        x -> transform(x,
            [:co, :trade_share, :nref] => ByRow((c,ts,nref) -> ts*(c - nref)) => :value,
            :trade_share => ByRow(_ -> :export) => :parameter
        ) |>
        x -> select(x, :row, :origin, :country => :destination, :parameter, :value) 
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