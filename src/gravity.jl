function gravity_model(
    X::AbstractRegionalTradeTable;
    esub = 4,
    SY_start = 1,
    SM_start = 1
    )

    goods = elements(X, :commodity) |> x -> x[!,:name]







