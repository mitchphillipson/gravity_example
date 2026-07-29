module gravity_example
    using WiNDCContainer
    const JuMP = WiNDCContainer.JuMP
    import MPSGE
    import MPSGE: MPSGEModel, @parameters, @sectors, @commodities, @consumers, @auxiliaries, @production, @input, @output, @demand, @final_demand, @endowment, @aux_constraint, set_start_value, fix
    import WiNDCContainer: WiNDCtable, table, sets, parameters, domain, elements
    import WiNDCContainer: calibrate, calibrate_fix_variables, calibrate_constraints
    import WiNDCContainer: base_table

    export calibrate

    using DataFrames

    include("structs.jl")
    export SimpleTable, domain, base_table, table, sets, elements, RegionalTradeTable,
             commodity_output, local_demand_percent, local_supply_percent, reference_absorption,
             reference_production

    include("data.jl")

    export create_data, create_trade

    include("calibrate.jl")

    export zero_profit, market_clearance

    include("reconstruction.jl")

    export reconstruct_table

    include("blog_data.jl")

    export create_blog_data, create_blog_trade

    include("gravity.jl")
    export gravity_model, calculate_new_flows




end # module gravity_example
