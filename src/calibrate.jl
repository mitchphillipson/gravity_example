function zero_profit(
        data::AbstractTable; 
        column::Symbol = :value, 
        output::Symbol = :value,
        parameter::Symbol = :zero_profit,
        minimal::Bool = true
    )
    X = table(data, :sector) |>
        x -> groupby(x, [:col, :state]) |>
        x -> combine(x, column => sum => output) |>
        x -> transform(x,
            :col => ByRow(_ -> (:zp, parameter)) => [:row, :parameter]
        ) |>
        x -> select(x, [:row, :col, :state, :parameter, output])
        
    if minimal
        X |>
            x -> select!(x, [:col, :state, :parameter, output])
    end

    return X
end


function market_clearance(
        data::AbstractTable; 
        column::Symbol = :value, 
        output::Symbol = :value,
        parameter::Symbol = :market_clearance,
        minimal::Bool = true
    )
    X = table(data, :commodity) |>
        x -> groupby(x, [:row, :state]) |>
        x -> combine(x, column => sum => output) |>
        x -> transform!(x, 
            :row => ByRow(_ -> (:mc, parameter)) => [:col, :parameter]
        ) |>
        x -> select(x, [:row, :col, :state, :parameter, output])
        
        
    if minimal
        X |>
            x -> select!(x, [:row, :state, :parameter, output])
    end
    return X
end






function WiNDCContainer.calibrate_fix_variables(M::JuMP.Model, X::AbstractTable)
    #table(X, :Import, :Export) |>
    #    x -> transform(x,
    #        [:value, :variable] => ByRow((val, var) -> JuMP.fix(var, val; force=true))
    #    ) 
end


function WiNDCContainer.calibrate_constraints(M::JuMP.Model, X::AbstractTable; lower_bound = .01, upper_bound = 10) 
    market_clearance(X; column = :variable, output = :market_clearance) |>
        x -> JuMP.@constraint(M, 
            market_clearance[i=1:size(x,1)],
            x[i,:market_clearance] == 0
        )

    zero_profit(X; column = :variable, output = :zero_profit) |>
        x -> JuMP.@constraint(M, 
            zero_profit[i=1:size(x,1)],
            x[i,:zero_profit] == 0
        )

end