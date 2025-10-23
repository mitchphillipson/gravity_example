function create_data(;goods::Integer = 3, sectors::Integer = 3, states::Integer = 3)
        
    Goods = Symbol.("g", 1:goods)
    Sectors = Symbol.("s", 1:sectors)
    States = Symbol.("state", 1:states)

    S = DataFrame([
        (name = :Intermediate_Demand, description = "Intermediate Demand", domain = :parameter),
        (name = :Intermediate_Supply, description = "Intermediate Supply", domain = :parameter),
        (name = :Import, description = "Import", domain = :parameter),
        (name = :Export, description = "Export", domain = :parameter),
        (name = :Value_Added, description = "Value Added", domain = :parameter),
        (name = :Use, description = "Use", domain = :parameter),
        (name = :Supply, description = "Supply", domain = :parameter),
        (name = :commodity, description = "Commodity", domain = :row),
        (name = :sector, description = "Sector", domain = :col),
        (name = :export, description = "Exports", domain = :col),
        (name = :import, description = "Imports", domain = :col),
        (name = :state, description = "State", domain = :state),
        (name = :value_added, description = "Value Added", domain = :row),
    ])

    E = DataFrame([
        vec([(name = g, description = "Good $g", set = :commodity) for g in Goods])...,
        vec([(name = s, description = "Sector $s", set = :sector) for s in Sectors])...,
        vec([(name = st, description = "State $st", set = :state) for st in States])...,
        (name = :export, description = "Exports", set = :export),
        (name = :export, description = "Exports", set = :Export),
        (name = :import, description = "Imports", set = :import),
        (name = :import, description = "Imports", set = :Import),
        (name = :value_added, description = "Value Added", set = :Value_Added),
        (name = :value_added, description = "Value Added", set = :value_added),
        (name = :intermediate_demand, description = "Intermediate Demand", set = :Intermediate_Demand),
        (name = :intermediate_supply, description = "Intermediate Supply", set = :Intermediate_Supply),
        (name = :intermediate_demand, description = "Intermediate Demand", set = :Use),
        (name = :export, description = "Exports", set = :Use),
        (name = :value_added, description = "Value Added", set = :Use),
        (name = :intermediate_supply, description = "Intermediate Supply", set = :Supply),
        (name = :import, description = "Imports", set = :Supply),
    ])



    data = DataFrame([
        vec([(row = g, col = s, state = st, parameter = :intermediate_demand, value = -10*rand())
            for g in Goods for s in Sectors for st in States])...,

        vec([(row = g, col = s, state = st, parameter = :value_added, value = -10*rand())
            for g in [:value_added] for s in Sectors for st in States])...,

        vec([(row = g, col = s, state = st, parameter = :export, value = -10*rand())
            for g in Goods for s in [:export] for st in States])...,

        vec([(row = g, col = s, state = st, parameter = :intermediate_supply, value = 10*rand())
            for g in Goods for s in Sectors for st in States])...,

        vec([(row = g, col = s, state = st, parameter = :import, value = 10*rand())
            for g in Goods for s in [:import] for st in States])...,

    ])

    T = SimpleTable(data, S, E, regularity_check = true)

    X, M = calibrate(T, lower_bound = 0.001, upper_bound = 1000)

    return X
end


function create_trade(X::AbstractTable; countries::Integer = 3)
    commodities = unique(table(X, :commodity).row)
    return DataFrame([
        vec([(commodity = c, country = r, flow = f, value = 10*rand())
        for c in commodities for r in Symbol.("country", 1:countries) for f in [:import, :export]])...
    ])
end
