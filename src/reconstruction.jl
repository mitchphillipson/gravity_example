function quantity(S::MPSGE.Sector, C::MPSGE.Commodity; sign = -1)
    return sign * MPSGE.value(S)*MPSGE.value(C)*MPSGE.value(MPSGE.compensated_demand(S,C; virtual=true))
end

function quantity(S::MPSGE.Sector, C::MPSGE.Commodity, nest::Symbol; sign = -1)
    try
        return sign * MPSGE.value(S)*MPSGE.value(C)*MPSGE.value(MPSGE.compensated_demand(S,C, nest; virtual=true))
    catch e
        return 0
    end
end

function quantity(H::MPSGE.Consumer, C::MPSGE.Commodity, nest::Symbol; sign = 1)
    if nest == :demand
        return sign * MPSGE.value(MPSGE.demand(H,C))*MPSGE.value(C)
    else
        return sign * MPSGE.value(C*MPSGE.endowment(H,C))
    end
end



function reconstruct_table(summary::RegionalTradeTable, M::MPSGE.MPSGEModel)

    goods = elements(summary, :commodity) |> x -> x[!,:name]
    states = elements(summary, :state) |> x -> x[!,:name]
    countries = elements(summary, :country) |> x -> x[!,:name]

    NREF = [
        (row = g, origin = origin, destination = dest, parameter = :intra_national, value = quantity(M[:A][g,dest], M[:PY][g,origin], :s, sign = 1))
        for g in goods, origin in states, dest in states
    ]  |> 
    vec  |>
    DataFrame

    MREF = [
        (row = g, origin = origin, destination = dest, parameter = :import, value = quantity(M[:A][g,dest], M[:PM][g,origin], sign = 1))
        for g in goods, origin in countries, dest in states
    ]  |>
    vec  |>
    DataFrame

    XREF = [
        (row = g, origin = origin, destination = dest, parameter = :export, value = quantity(M[:X_sec][g,dest], M[:PY][g,origin], sign = 1))
        for g in goods, origin in states, dest in countries
    ]  |>
    vec  |>
    DataFrame


    return RegionalTradeTable(
        vcat(NREF, MREF, XREF),
        sets(summary),
        elements(summary)
    )

end
