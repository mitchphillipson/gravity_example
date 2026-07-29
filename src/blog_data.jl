function create_blog_data()
        
    Goods = [:g1]
    Sectors = [:sec1]
    States = Symbol.("state", 1:3)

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
        (row = :g1, col = :sec1, state = :state1, parameter = :intermediate_demand, value = -30.0),
        (row = :g1, col = :export, state = :state1, parameter = :export,            value = -15.0),
        (row = :g1, col = :sec1, state = :state1, parameter = :intermediate_supply, value = 40.0),
        (row = :g1, col = :import, state = :state1, parameter = :import,            value = 5.0),

        (row = :g1, col = :sec1, state = :state2, parameter = :intermediate_demand, value = -20.0),
        (row = :g1, col = :export, state = :state2, parameter = :export,            value = -3.0),
        (row = :g1, col = :sec1, state = :state2, parameter = :intermediate_supply, value = 18.0),
        (row = :g1, col = :import, state = :state2, parameter = :import,            value = 5.0),

        (row = :g1, col = :sec1, state = :state3, parameter = :intermediate_demand, value = -15.0),
        (row = :g1, col = :export, state = :state3, parameter = :export,            value = -17.0),
        (row = :g1, col = :sec1, state = :state3, parameter = :intermediate_supply, value = 30.0),
        (row = :g1, col = :import, state = :state3, parameter = :import,            value = 2.0),
    ])

    return SimpleTable(data, S, E)
end

function create_blog_trade(X::AbstractTable)
    return DataFrame([
        (commodity = :g1, country = :country1, flow = :import, value = 10.0),
        (commodity = :g1, country = :country1, flow = :export, value = 5.0),

        (commodity = :g1, country = :country2, flow = :import, value = 15.0),
        (commodity = :g1, country = :country2, flow = :export, value = 7.0),

        (commodity = :g1, country = :country3, flow = :import, value = 20.0),
        (commodity = :g1, country = :country3, flow = :export, value = 10.0),
    ])
end