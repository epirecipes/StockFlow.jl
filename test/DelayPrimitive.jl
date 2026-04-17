using Test
using StockFlow
using LabelledArrays
using Catlab

@testset "DelayStockAndFlowp basics" begin
    f_inf(u, uhist, p, t) = p.β * u.S * uhist.I
    f_rec(u, p, t) = p.γ * u.I

    sir = DelayStockAndFlowp(
        (:S, :I, :R),
        ((:inf => f_inf, :S => :I) => :S,
         (:rec => f_rec, :I => :R) => :I);
        delays=((:inf, :I, 2.0),)
    )

    @test ns(sir) == 3
    @test nf(sir) == 2
    @test ndelays(sir) == 1
    @test delayflow(sir, 1) == 1
    @test delaystock(sir, 1) == 2
    @test delaylag(sir, 1) == 2.0
    @test flowdelays(sir, 1) == [1]
    @test isempty(flowdelays(sir, 2))

    rhs = delayfield(sir)
    u = LVector(S=10.0, I=2.0, R=0.0)
    du = LVector(S=0.0, I=0.0, R=0.0)
    p = LVector(β=2.0, γ=0.5)
    h(p, t; idxs=nothing) = begin
        values = [100.0, 3.0, 0.0]
        isnothing(idxs) ? values : values[idxs]
    end

    rhs(du, u, h, p, 0.0)
    @test du.S ≈ -60.0
    @test du.I ≈ 59.0
    @test du.R ≈ 1.0

    @test_throws ArgumentError vectorfield(sir)
    @test checkfls(sir, u, p) == "Great! Links dependency check passed!"

    open_sir = Open(sir, [:I])
    @test open_sir isa OpenDelayStockAndFlowp
    @test apex(open_sir) == sir
end

@testset "DelayStockAndFlowp validates historical-only dependencies" begin
    f_inf(u, uhist, p, t) = p.β * u.S * uhist.I

    sir = DelayStockAndFlowp(
        (:S, :I),
        ((:inf => f_inf, :S => :I) => :S,);
        delays=((:inf, :I, 2.0),)
    )

    u = LVector(S=10.0, I=2.0)
    p = LVector(β=2.0)

    @test checkfls(sir, u, p) == "Great! Links dependency check passed!"
end

@testset "DelayStockAndFlowp without delays stays ODE-compatible" begin
    f_move(u, p, t) = p.k * u.S

    move = DelayStockAndFlowp(
        (:S, :I),
        ((:move => f_move, :S => :I) => :S);
        delays=()
    )

    rhs = vectorfield(move)
    dde_rhs = delayfield(move)
    u = LVector(S=4.0, I=1.0)
    du = LVector(S=0.0, I=0.0)
    du_dde = LVector(S=0.0, I=0.0)
    p = LVector(k=0.5)
    h(p, t; idxs=nothing) = begin
        values = [99.0, 100.0]
        isnothing(idxs) ? values : values[idxs]
    end

    rhs(du, u, p, 0.0)
    dde_rhs(du_dde, u, h, p, 0.0)
    @test du.S ≈ -2.0
    @test du.I ≈ 2.0
    @test du_dde.S ≈ du.S
    @test du_dde.I ≈ du.I
end

@testset "StockAndFlowp delayfield wraps vectorfield" begin
    f_move(u, p, t) = p.k * u.S

    move = StockAndFlowp(
        (:S, :I),
        ((:move => f_move, :S => :I) => :S)
    )

    rhs = vectorfield(move)
    dde_rhs = delayfield(move)
    u = LVector(S=4.0, I=1.0)
    du = LVector(S=0.0, I=0.0)
    du_dde = LVector(S=0.0, I=0.0)
    p = LVector(k=0.5)

    rhs(du, u, p, 0.0)
    dde_rhs(du_dde, u, nothing, p, 0.0)
    @test du_dde.S ≈ du.S
    @test du_dde.I ≈ du.I
end

@testset "DelayStockAndFlowp rejects duplicate delay specs" begin
    f_inf(u, uhist, p, t) = p.β * u.S * uhist.I
    f_rec(u, p, t) = p.γ * u.I

    @test_throws ArgumentError DelayStockAndFlowp(
        (:S, :I, :R),
        ((:inf => f_inf, :S => :I) => :S,
         (:rec => f_rec, :I => :R) => :I);
        delays=((:inf, :I, 2.0), (:inf, :I, 5.0))
    )
end

@testset "DelayStockAndFlowp validation rejects unused delayed stocks" begin
    f_inf(u, uhist, p, t) = p.β * u.S

    sir = DelayStockAndFlowp(
        (:S, :I),
        ((:inf => f_inf, :S => :I) => :S,);
        delays=((:inf, :I, 2.0),)
    )

    u = LVector(S=10.0, I=2.0)
    p = LVector(β=2.0)

    @test_throws StockFlow.UnusedLinkedStockError checkfls(sir, u, p)
end
