function gravity_model(T::RT) where RT<:AbstractRegionalTradeTable

    esub = 1

    goods = elements(T, :commodity) |> x -> x[!,:name]
    states = elements(T, :state) |> x -> x[!,:name]
    countries = elements(T, :country) |> x -> x[!,:name]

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
            @aux_constraint(M, SM[g,r],
                SM[g,r]*PM[g,r] - PFX[g]
            )
    end



    fix.(PFX, 1)


    return M
end



function calculate_new_flows(
        T::RT,
        trade_impedance::Dict{Tuple{Symbol, Symbol, Symbol}, Num} 
    ) where {RT<:AbstractRegionalTradeTable, Num<:Real}


    M = gravity_model(T)
    MPSGE.solve!(M, cumulative_iteration_limit = 0)

    # to do - Check if solved

    goods = elements(T, :commodity) |> x -> x[!,:name]
    states = elements(T, :state) |> x -> x[!,:name]
    countries = elements(T, :country) |> x -> x[!,:name]

    for g∈goods, s1∈states, s2∈states
        value = get(trade_impedance, (g,s1,s2), missing)
        value = ismissing(value) ? trade_impedance[g,s2,s1] : value
        MPSGE.set_value!(M[:tau_d][g,s1,s2], value)
    end

    for g∈goods, s∈states, c∈countries
        value = trade_impedance[g,s,c]
        MPSGE.set_value!(M[:tau_m][g,s,c], value)
        MPSGE.set_value!(M[:tau_x][g,s,c], value)
    end;



    fix.(M[:SY], MPSGE.value.(M[:SY]));
    fix.(M[:SM], MPSGE.value.(M[:SM]));

    MPSGE.solve!(M)

    # Solve 3: 

    MPSGE.unfix.(M[:SY])
    MPSGE.set_lower_bound.(M[:SY], .1*MPSGE.start_value.(M[:SY]))
    MPSGE.set_upper_bound.(M[:SY], 2*MPSGE.start_value.(M[:SY]))

    MPSGE.unfix.(M[:SM])
    MPSGE.set_lower_bound.(M[:SM], .1*MPSGE.start_value.(M[:SM]))
    MPSGE.set_upper_bound.(M[:SM], 2*MPSGE.start_value.(M[:SM]))

    MPSGE.solve!(M)


    # Reconstruct Table
    return (reconstruct_table(T, M), M)

end