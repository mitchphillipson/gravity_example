using Pkg
Pkg.activate(".")
Pkg.instantiate()

using gravity_example
using DataFrames

using gravity_example.JuMP

using MPSGE
import PlotlyJS
const PS = PlotlyJS


X = create_data()
trade = create_trade(X)
T = RegionalTradeTable(X, trade)


# Checking Identities

table(T, :Intra_National) |>
    x -> groupby(x, [:row, :origin]) |>
    x -> combine(x,
        :value => sum => :value
    )
table(X, :Intermediate_Supply) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :supply) |>
    x -> rename(x, :state => :origin)

table(T, :Intra_National) |>
    x -> groupby(x, [:row, :destination]) |>
    x -> combine(x,
        :value => sum => :value
    )
table(X, :Intermediate_Demand, :Export, :Import) |>
    x -> groupby(x, [:row, :state]) |>
    x -> combine(x, :value => sum => :demand) |>
    x -> rename(x, :state => :destination)


esub = 1


goods = elements(T, :commodity) |> x -> x[!,:name]
states = elements(T, :state) |> x -> x[!,:name]
countries = elements(T, :country) |> x -> x[!,:name]

begin
    M = MPSGEModel()

    @parameters(M, begin
        sy0[g=goods, s=states], 1
        tau_d[g=goods, s1=states, s2=states], 1
        tau_m[g=goods, s=states, c=countries], 1
        tau_x[g=goods, s=states, c=countries], 1
    end)

    @sectors(M, begin
        A[g=goods, s=states], (description = "Absorption")
        X_sec[g=goods, c=countries], (description = "Shadow sector for exports")
    end)

    @commodities(M, begin
        PA[g=goods, s=states], (description = "Demand Price -- absorption in state S", lower_bound = 0.001)
        PY[g=goods, s=states], (description = "Output price in state S", lower_bound = 0.001)
        PM[g=goods, c=countries], (description = "Import Price", lower_bound = 0.001)
        PFX[g=goods], (description = "Price Level")
        X_com[g=goods, c=countries], (description = "Shadow commodity for Export Price", lower_bound = 0.001)
    end)

    @consumers(M, begin
        RA[g=goods]
        X[g=goods, c=countries], (description = "Export demand")
        FD[g=goods, s=states], (description = "Final Demand")
    end)

    @auxiliaries(M, begin
        SY[g=goods, s=states], (description = "Output Supply")
        SM[g=goods, c=countries], (description = "Import Supply")
    end)

    set_start_value.(SY, 1)
    set_start_value.(SM, 1)

    vcat(
        table(T, :Intra_National, :Import),
        reference_absorption(T),
    ) |>
    x -> Dict(
        (row[:row], row[:origin], row[:destination], row[:parameter]) => row[:value] for row in eachrow(x)
    ) |> x -> 
    @production(M, A[g=goods, s=states], [t=0, s=esub, imports=>s=2*esub, domestic=>s=2*esub, national=>domestic=4*esub], begin
        @output(PA[g,s], x[g,s,s, :reference_absorption], t)

        @input(PY[g,s], tau_d[g,s,s]*x[g,s,s,:intra_national], domestic, reference_price = 1/tau_d[g,s,s])
        @input(PY[g,origin=filter(y->y!=s, states)], tau_d[g,origin,s]*x[g,origin,s,:intra_national], national, reference_price = 1/tau_d[g,origin,s])

        @input(PM[g, r=countries], tau_m[g,s,r]*x[g,r,s,:import], imports, reference_price = 1/tau_m[g,s,r])
    end)


    table(T, :Export) |>
    x -> Dict(
        (row[:row], row[:origin], row[:destination], row[:parameter]) => row[:value] for row in eachrow(x)
    ) |>
    x -> 
    @production(M, X_sec[g=goods, c=countries], [t=0, s=2*esub], begin
        @output(X_com[g,c], sum(x[g,s,c,:export] for s∈states; init=0), t)
        @input(PY[g, s=states], tau_x[g,s,c]*x[g,s,c,:export], s, reference_price=1/tau_x[g,s,c])
    end)



    table(T, :Export) |>
    x -> Dict(
        (row[:row], row[:origin], row[:destination], row[:parameter]) => row[:value] for row in eachrow(x)
    ) |>
    x -> 
    @demand(M, X[g=goods, c=countries], begin
        @final_demand(X_com[g,c], sum(x[g,s,c,:export] for s∈states; init=0))
        @endowment(PFX[g], sum(x[g,s,c,:export] for s∈states; init=0))
    end)

    pfxendow = vcat(
        table(T, :Import),
        reference_production(T)
    ) |>
    x -> combine(x, :value => (y -> 4*sum(y)) => :value) |>
    x -> x[1, :value]

    vcat(
        table(T, :Import),
        reference_production(T)
    ) |>
    x -> Dict(
        (row[:row], row[:origin], row[:destination], row[:parameter]) => row[:value] for row in eachrow(x)
    ) |>
    x ->
    @demand(M, RA[g=goods], begin
        @final_demand(PFX[g], pfxendow + sum(x[g,c,s,:import]*SM[g,c] for c∈countries, s∈states; init=0) + sum(x[g,s,s,:reference_production]*SY[g,s] for s∈states; init=0))
        @endowment(PFX[g], 1.0*pfxendow)
        @endowment(PY[g,s=states], x[g,s,s,:reference_production]*SY[g,s])
        @endowment(PM[g,c=countries], sum(x[g,c,s,:import]*SM[g,c] for s∈states; init=0))
    end)

        
    reference_absorption(T) |>
    x -> Dict(
        (row[:row], row[:origin],row[:parameter]) => row[:value] for row in eachrow(x)
    ) |>
    x ->
    @demand(M, FD[g=goods, s=states], begin
        @final_demand(PA[g,s], x[g,s,:reference_absorption])
        @endowment(PFX[g], 1.0*x[g,s,:reference_absorption])
    end)


    for g∈goods, s∈states
        @aux_constraint(M, SY[g,s],
            SY[g,s]*PY[g,s] - sy0[g,s]*PFX[g]
        )
    end

    for g∈goods, r∈countries
    # if sum(Mref[s,r] for s∈states) != 0
            @aux_constraint(M, SM[g,r],
                SM[g,r]*PM[g,r] - PFX[g]
            )
    # end
    end



    fix.(PFX, 1)

end


solve!(M, cumulative_iteration_limit=0)


# Solve 2: Find point to ensure convexity

## Domestic Iceberg

for g∈goods, s1∈states, s2∈states
    set_value!(M[:tau_d][g,s1,s2], s1==s2 ? 1 : 20)
end

## Foreign Iceberg
for g∈goods, s∈states, c∈countries
    set_value!(M[:tau_m][g,s,c], 2)
    set_value!(M[:tau_x][g,s,c], 2)
end;

fix.(M[:SY], value.(M[:SY]));
fix.(M[:SM], value.(M[:SM]));

solve!(M)


# Solve 3: Computing the trade flows
#set_start_value.(all_variables(M), value.(all_variables(M))); #??

unfix.(M[:SY])
set_lower_bound.(
    M[:SY],
    .1*start_value.(M[:SY])
    )

set_upper_bound.(
    M[:SY],
    2*start_value.(M[:SY])
    )


unfix.(M[:SM])
set_lower_bound.(
    M[:SM],
    .1*start_value.(M[:SM])
    )

set_upper_bound.(
    M[:SM],
    2*start_value.(M[:SM])
    )

solve!(M)

#end
# Step 4: Verify trade flows


N = reconstruct_table(T, M)

outerjoin(
    table(T),
    table(N),
    on = [:row, :origin, :destination, :parameter],
    renamecols = "_T" => "_N"
)


# Compare

## Absorption
innerjoin(
    reference_absorption(T) |> x -> select(x, :row, :origin,:value => :old),
    reference_absorption(N) |> x -> select(x, :row, :origin,:value => :new),
    on = [:row, :origin]
)

## Production
innerjoin(
    reference_production(T) |> x -> select(x, :row, :origin,:value => :old),
    reference_production(N) |> x -> select(x, :row, :origin,:value => :new),
    on = [:row, :origin]
)

## Intra National

df = innerjoin(
    table(T) |> x -> rename(x, :value => :old),
    table(N) |> x -> rename(x, :value => :new),
    on = [:row, :origin, :destination, :parameter]
) |>
x -> subset(x, :row => ByRow(==(:g1))) |>
x -> transform(x, 
    [:new, :old] => ByRow(-) => :diff
)

X_AXIS = df |> x -> unique(x[:, :origin])
Y_AXIS = df |> x -> unique(x[:, :destination])
DATA = df |>
    x -> Dict(
        (row[:origin], row[:destination]) => row[:diff] for row in eachrow(x)
    ) |>
    z -> [get(z, (x, y), 0) for y in Y_AXIS, x in X_AXIS]

PS.plot(
    PS.heatmap(
        x = X_AXIS,
        y = Y_AXIS,
        z = DATA,
        colorscale = "RdBu",
        #colorbar = Dict("title" => "Difference in Trade Flow")
    )
)