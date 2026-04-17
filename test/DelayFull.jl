using Test
using StockFlow
using LabelledArrays
using Catlab

@testset "DelayStockAndFlow basics" begin
    v_inf(u, uN, p, t) = p.β * u.S * u.I
    v_rec(u, uN, p, t) = p.γ * u.I

    sir = DelayStockAndFlow(
        (:S => (:F_NONE, :inf, :v_inf, :SV_NONE),
         :I => (:inf, :rec, (:v_inf, :v_rec), :SV_NONE),
         :R => (:rec, :F_NONE, :V_NONE, :SV_NONE)),
        (:inf => :v_inf, :rec => :v_rec),
        (:v_inf => v_inf, :v_rec => v_rec),
        ();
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
    p = LVector(β=3.0, γ=0.5)
    h(p, t; idxs=nothing) = begin
        values = [100.0, 4.0, 0.0]
        isnothing(idxs) ? values : values[idxs]
    end

    rhs(du, u, h, p, 0.0)
    @test du.S ≈ -120.0
    @test du.I ≈ 119.0
    @test du.R ≈ 1.0

    @test_throws ArgumentError vectorfield(sir)
    @test checkfls(sir, u, p) == "Great! Links dependency check passed!"

    open_sir = Open(sir, foot((:I,), (), ()))
    @test open_sir isa OpenDelayStockAndFlow
    @test apex(open_sir) == sir
end

@testset "DelayStockAndFlowF basics" begin
    sir = DelayStockAndFlowF(
        (:S => (:F_NONE, :inf, :SV_NONE),
         :I => (:inf, :rec, :SV_NONE),
         :R => (:rec, :F_NONE, :SV_NONE)),
        (:β, :γ),
        (:v_mass_action => ((:S, :I) => :*),
         :v_inf => ((:v_mass_action, :β) => :*),
         :v_rec => ((:I, :γ) => :*)),
        (:inf => :v_inf, :rec => :v_rec),
        ();
        delays=((:inf, :I, 2.0),)
    )

    @test ndelays(sir) == 1
    @test delayflow(sir, 1) == 1
    @test delaystock(sir, 1) == 2

    rhs = delayfield(sir)
    u = LVector(S=10.0, I=2.0, R=0.0)
    du = LVector(S=0.0, I=0.0, R=0.0)
    p = LVector(β=3.0, γ=0.5)
    h(p, t; idxs=nothing) = begin
        values = [100.0, 4.0, 0.0]
        isnothing(idxs) ? values : values[idxs]
    end

    rhs(du, u, h, p, 0.0)
    @test du.S ≈ -120.0
    @test du.I ≈ 119.0
    @test du.R ≈ 1.0

    @test_throws ArgumentError vectorfield(sir)
    @test checkfls(sir, u, p) == "Great! Links dependency check passed!"

    open_sir = Open(sir, foot((:I,), (), ()))
    @test open_sir isa OpenDelayStockAndFlowF
    @test apex(open_sir) == sir
end

@testset "DelayStockAndFlowF validation accepts delayed stocks via sums" begin
    sir = DelayStockAndFlowF(
        (:S => (:F_NONE, :inf, :N),
         :I => (:inf, :F_NONE, :N)),
        (:β,),
        (:v_inf => ((:N, :β) => :*),),
        (:inf => :v_inf,),
        (:N,);
        delays=((:inf, :I, 2.0),)
    )

    u = LVector(S=10.0, I=2.0)
    p = LVector(β=0.5)

    @test checkfls(sir, u, p) == "Great! Links dependency check passed!"
end

@testset "StockAndFlowF delayfield wraps vectorfield" begin
    move = StockAndFlowF(
        (:S => (:F_NONE, :move, :SV_NONE),
         :I => (:move, :F_NONE, :SV_NONE)),
        (:k,),
        (:v_move => ((:S, :k) => :*),),
        (:move => :v_move,),
        ()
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

@testset "DelayStockAndFlowF promotes full-schema models" begin
    base = StockAndFlowF(
        (:S => (:F_NONE, :move, :SV_NONE),
         :I => (:move, :F_NONE, :SV_NONE)),
        (:k,),
        (:v_move => ((:S, :k) => :*),),
        (:move => :v_move,),
        ()
    )

    delayed = DelayStockAndFlowF(base; delays=((:move, :S, 1.5),))
    copied = DelayStockAndFlowF(delayed)

    @test delayed isa DelayStockAndFlowF
    @test ndelays(delayed) == 1
    @test delaylag(delayed, 1) == 1.5
    @test copied == delayed
end

@testset "DelayStockAndFlowF rejects duplicate delay specs" begin
    @test_throws ArgumentError DelayStockAndFlowF(
        (:S => (:F_NONE, :inf, :SV_NONE),
         :I => (:inf, :rec, :SV_NONE),
         :R => (:rec, :F_NONE, :SV_NONE)),
        (:β, :γ),
        (:v_mass_action => ((:S, :I) => :*),
         :v_inf => ((:v_mass_action, :β) => :*),
         :v_rec => ((:I, :γ) => :*)),
        (:inf => :v_inf, :rec => :v_rec),
        ();
        delays=((:inf, :I, 2.0), (:inf, :I, 5.0))
    )
end

@testset "DelayStockAndFlowF validation rejects unused delayed stocks" begin
    sir = DelayStockAndFlowF(
        (:S => (:F_NONE, :move, :SV_NONE),
         :I => (:move, :F_NONE, :SV_NONE)),
        (:k,),
        (:v_move => ((:S, :k) => :*),),
        (:move => :v_move,),
        ();
        delays=((:move, :I, 2.0),)
    )

    u = LVector(S=4.0, I=1.0)
    p = LVector(k=0.5)

    @test_throws StockFlow.UnusedLinkedStockError checkfls(sir, u, p)
end
