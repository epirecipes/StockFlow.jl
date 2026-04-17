# Delayed models

StockFlow.jl supports constant-lag delays in both the primitive and full
schemas.

- Primitive schema: `DelayStockAndFlowp`
- Full function-backed schema: `DelayStockAndFlow`
- Full expression-backed schema: `DelayStockAndFlowF`

For delayed models, use `delayfield(model)` instead of `vectorfield(model)`.
The returned function has DDE-style signature
`f(du, u, h, p, t)`, where `h(p, τ; idxs=...)` supplies historical stock values.

`checkfls(model, u0, p)` validates the declared dependencies before solving. For
delayed models it also checks that each delayed stock can actually influence the
target flow, either directly or through a linked sum variable.

## Minimal full-schema example

```julia
using StockFlow
using LabelledArrays

delay_sir = DelayStockAndFlowF(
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

u0 = LVector(S=10.0, I=2.0, R=0.0)
p = LVector(β=3.0, γ=0.5)

checkfls(delay_sir, u0, p)

rhs = delayfield(delay_sir)
du = LVector(S=0.0, I=0.0, R=0.0)

history(p, t; idxs=nothing) = begin
    values = [100.0, 4.0, 0.0]
    isnothing(idxs) ? values : values[idxs]
end

rhs(du, u0, history, p, 0.0)
du
```

Here the infection flow uses the historical value of `I` at `t - 2.0`, while
the recovery flow remains an ordinary ODE flow.

## Delays through sum variables

Delayed stocks can also affect a flow indirectly through a linked sum variable.

```julia
delay_sum = DelayStockAndFlowF(
    (:S => (:F_NONE, :inf, :N),
     :I => (:inf, :F_NONE, :N)),
    (:β,),
    (:v_inf => ((:N, :β) => :*),),
    (:inf => :v_inf,),
    (:N,);
    delays=((:inf, :I, 2.0),)
)

u0 = LVector(S=10.0, I=2.0)
p = LVector(β=0.5)

checkfls(delay_sum, u0, p)
```

This passes validation because `I` contributes to the linked sum `N`, so
changing the historical value of `I` changes the flow.

## Composing delayed and non-delayed models

Mixed composition promotes plain full-schema models into the delay schema when
needed, so composed models preserve delay metadata.

```julia
using StockFlow.Syntax
using StockFlow.Syntax.Composition

delayed_inf = DelayStockAndFlowF(
    (:S => (:F_NONE, :inf, :SV_NONE),
     :I => (:inf, :F_NONE, :SV_NONE)),
    (:β,),
    (:v_mass_action => ((:S, :I) => :*),
     :v_inf => ((:v_mass_action, :β) => :*)),
    (:inf => :v_inf,),
    ();
    delays=((:inf, :I, 2.0),)
)

recovery = StockAndFlowF(
    (:I => (:F_NONE, :rec, :SV_NONE),
     :R => (:rec, :F_NONE, :SV_NONE)),
    (:γ,),
    (:v_rec => ((:I, :γ) => :*),),
    (:rec => :v_rec,),
    ()
)

delay_sir = @compose delayed_inf recovery begin
    (inf_model, rec_model)
    (inf_model, rec_model) ^ I => ()
end

delay_sir isa DelayStockAndFlowF
ndelays(delay_sir)
```

The resulting `delay_sir` can be checked with `checkfls(delay_sir, u0, p)` and
integrated with `delayfield(delay_sir)`.
