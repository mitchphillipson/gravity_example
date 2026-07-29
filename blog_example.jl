using gravity_example
using DataFrames

using gravity_example.JuMP

using MPSGE
import PlotlyJS
const PS = PlotlyJS

base_data = create_blog_data()
trade = create_blog_trade(base_data)
T = RegionalTradeTable(base_data, trade)

goods = elements(T, :commodity) |> x -> x[!,:name]
states = elements(T, :state) |> x -> x[!,:name]
countries = elements(T, :country) |> x -> x[!,:name]



positions = Dict(
    :state1 => (0,0),
    :state2 => (2,0),
    :state3 => (3,1),
    :country1 => (-.5,1),
    :country2 => (1,-1),
    :country3 => (3,1.5),
)

trade_impedance = Dict(
    (:g1, s, dest ) => 1+sum((positions[s] .- positions[dest]).^2)^0.5
    for s∈states, dest∈union(states, countries)
)


N, M = calculate_new_flows(T, trade_impedance);



df = outerjoin(
    table(T),
    table(N),
    on = [:row, :origin, :destination, :parameter],
    renamecols = "_T" => "_N"
) |>
x -> select(x, :row, :origin, :destination, :value_T => :production_shares, :value_N => :gravity_model) |> 
x -> stack(x, [:production_shares, :gravity_model], variable_name = :model, value_name = :value) |>
x -> transform(x,
    :model => ByRow(m -> m == "production_shares" ? "Production Shares" : "Gravity Model") => :description
);


p = PS.plot(
    df |> x -> subset(x, :origin => ByRow(∈(states))),
    x = :destination,
    y = :value,
    facet_col = :origin,
    color = :description,
    text = :description,
    kind = "bar",
    PS.Layout(
        title = "Comparing Export Values flowing into the Destination",
    )
)

open("images/exports.html", "w") do io
    PS.PlotlyBase.to_html(io, p.plot)
end



p = PS.plot(
    df |> x -> subset(x, :destination => ByRow(∈(states))),
    x = :origin,
    y = :value,
    facet_col = :destination,
    color = :description,
    text = :description,
    kind = "bar",
    PS.Layout(
        title = "Comparing Import Values flowing into the Destination",
    )
)


open("images/imports.html", "w") do io
    PS.PlotlyBase.to_html(io, p.plot)
end