export TheoryStockAndFlowp, AbstractStockAndFlowp, StockAndFlowp, OpenStockAndFlowpOb, OpenStockAndFlowp,
TheoryDelayStockAndFlowp, AbstractDelayStockAndFlowp, DelayStockAndFlowp, OpenDelayStockAndFlowpOb, OpenDelayStockAndFlowp,
checkfls, upstock, downstock, linkstock, linkflow, ndelays, delayname, delayflow, delaystock, delaylag, flowdelays,
stockdelays, delayfield
# define the primitive schema (including attributes)
@present TheoryStockAndFlowp(FreeSchema) begin

# Objects:
  Flow::Ob
  Stock::Ob
  Link::Ob

# Morphisms:
  u::Hom(Flow, Stock)
  d::Hom(Flow, Stock)
  s::Hom(Link, Stock)
  t::Hom(Link, Flow)

# Attributes:
  Name::AttrType
  FuncFlow::AttrType
  
  sname::Attr(Stock, Name)
  fname::Attr(Flow, Name)
  ϕf::Attr(Flow, FuncFlow)
end

@abstract_acset_type AbstractStockAndFlowp
@acset_type StockAndFlowpUntyped(TheoryStockAndFlowp, index=[:u,:d,:s,:t]) <: AbstractStockAndFlowp

const StockAndFlowp = StockAndFlowpUntyped{Symbol,Function} 
# open stock and flow diagram
const OpenStockAndFlowpObUntyped, OpenStockAndFlowpUntyped = OpenACSetTypes(StockAndFlowpUntyped,:Stock)
const OpenStockAndFlowpOb = OpenStockAndFlowpObUntyped{Symbol,Function}
const OpenStockAndFlowp = OpenStockAndFlowpUntyped{Symbol,Function}

Open(p::AbstractStockAndFlowp) = OpenStockAndFlowp(p, map(x->FinFunction([x], ns(p)), 1:ns(p))...)
Open(p::AbstractStockAndFlowp, legs...) = begin
  s_idx = Dict(sname(p, s)=>s for s in 1:ns(p))
  OpenStockAndFlowp(p, map(l->FinFunction(map(i->s_idx[i], l), ns(p)), legs)...)
end
Open(n, p::AbstractStockAndFlowp, m) = Open(p, n, m)

@present TheoryDelayStockAndFlowp <: TheoryStockAndFlowp begin
  Delay::Ob

  df::Hom(Delay, Flow)
  ds::Hom(Delay, Stock)

  Lag::AttrType
  delayname::Attr(Delay, Name)
  lag::Attr(Delay, Lag)
end

@abstract_acset_type AbstractDelayStockAndFlowp <: AbstractStockAndFlowp
@acset_type DelayStockAndFlowpUntyped(TheoryDelayStockAndFlowp, index=[:u,:d,:s,:t,:df,:ds]) <: AbstractDelayStockAndFlowp

const DelayStockAndFlowp = DelayStockAndFlowpUntyped{Symbol,Function,Float64}
const OpenDelayStockAndFlowpObUntyped, OpenDelayStockAndFlowpUntyped = OpenACSetTypes(DelayStockAndFlowpUntyped,:Stock)
const OpenDelayStockAndFlowpOb = OpenDelayStockAndFlowpObUntyped{Symbol,Function,Float64}
const OpenDelayStockAndFlowp = OpenDelayStockAndFlowpUntyped{Symbol,Function,Float64}

Open(p::AbstractDelayStockAndFlowp) = OpenDelayStockAndFlowp(p, map(x->FinFunction([x], ns(p)), 1:ns(p))...)
Open(p::AbstractDelayStockAndFlowp, legs...) = begin
  s_idx = Dict(sname(p, s)=>s for s in 1:ns(p))
  OpenDelayStockAndFlowp(p, map(l->FinFunction(map(i->s_idx[i], l), ns(p)), legs)...)
end
Open(n, p::AbstractDelayStockAndFlowp, m) = Open(p, n, m)


StockAndFlowp(s,f) = begin
	d = StockAndFlowp()

    s = vectorify(s)
    add_stocks!(d,length(s),sname=s)

    s_idx = state_dict(s)
    f = vectorify(f)
    for (i, ((fattr,uds),ls)) in enumerate(f)
      fn = first(fattr)
      ff = last(fattr)
    	sui = s_idx[first(uds)]
    	sdi = s_idx[last(uds)]
    	ls = vectorify(ls)
    	add_flow!(d,sui,sdi,fname=fn,ϕf=ff)
    	add_links!(d,map(x->s_idx[x],ls),repeat([i], length(ls)), length(ls))
    end
    d
end

DelayStockAndFlowp(s,f; delays=()) = begin
    d = DelayStockAndFlowp()

    s = vectorify(s)
    add_stocks!(d,length(s),sname=s)

    s_idx = state_dict(s)
    f_idx = Dict{Symbol,Int}()
    f = vectorify(f)
    for (i, ((fattr,uds),ls)) in enumerate(f)
      fn = first(fattr)
      ff = last(fattr)
      sui = s_idx[first(uds)]
      sdi = s_idx[last(uds)]
      ls = vectorify(ls)
      add_flow!(d,sui,sdi,fname=fn,ϕf=ff)
      add_links!(d,map(x->s_idx[x],ls),repeat([i], length(ls)), length(ls))
      f_idx[fn] = i
    end

    delay_specs = if delays isa Tuple && length(delays) == 0
      Any[]
    elseif delays isa Tuple && length(delays) == 3 && delays[1] isa Symbol && delays[2] isa Symbol
      [delays]
    elseif delays isa Tuple
      collect(delays)
    else
      vectorify(delays)
    end

    seen = Set{Tuple{Symbol,Symbol}}()
    for (flow_name, stock_name, delay_value) in delay_specs
      haskey(f_idx, flow_name) || throw(ArgumentError("unknown flow in delay specification: $flow_name"))
      haskey(s_idx, stock_name) || throw(ArgumentError("unknown stock in delay specification: $stock_name"))

      key = (flow_name, stock_name)
      key in seen && throw(ArgumentError("duplicate delay specification for flow $flow_name and stock $stock_name"))
      push!(seen, key)

      add_delay!(
        d,
        f_idx[flow_name],
        s_idx[stock_name];
        delayname=Symbol("$(flow_name)_$(stock_name)_delay"),
        lag=Float64(delay_value)
      )
    end

    d
end

add_flow!(p::AbstractStockAndFlowp,su,sd;kw...) = add_part!(p,:Flow;u=su,d=sd,kw...)
add_flows!(p::AbstractStockAndFlowp,su,sd,n;kw...) = add_parts!(p,:Flow,n;u=su,d=sd,kw...)

add_stock!(p::AbstractStockAndFlowp;kw...) = add_part!(p,:Stock;kw...) 
add_stocks!(p::AbstractStockAndFlowp,n;kw...) = add_parts!(p,:Stock,n;kw...)

add_link!(p::AbstractStockAndFlowp,ss,ft;kw...) = add_part!(p,:Link;s=ss,t=ft,kw...)
add_links!(p::AbstractStockAndFlowp,ss,ft,n;kw...) = add_parts!(p,:Link,n;s=ss,t=ft,kw...)  

add_delay!(p::AbstractDelayStockAndFlowp,flow,stock;kw...) = add_part!(p,:Delay;df=flow,ds=stock,kw...)
add_delays!(p::AbstractDelayStockAndFlowp,flow,stock,n;kw...) = add_parts!(p,:Delay,n;df=flow,ds=stock,kw...)

ns(p::AbstractStockAndFlowp) = nparts(p,:Stock) #number of stocks
nf(p::AbstractStockAndFlowp) = nparts(p,:Flow) #number of flows
nl(p::AbstractStockAndFlowp) = nparts(p,:Link) #number of links

sname(p::AbstractStockAndFlowp,s) = subpart(p,s,:sname) # return the stocks name with index of s
fname(p::AbstractStockAndFlowp,f) = subpart(p,f,:fname) # return the flows name with index of f

funcFlow(p::AbstractStockAndFlowp,f) = subpart(p,f,:ϕf)
funcFlows(p::AbstractStockAndFlowp)=begin
    fnames = [fname(p, f) for f in 1:nf(p)]
    LVector(;[(fnames[f]=>funcFlow(p, f)) for f in 1:nf(p)]...)
end

# return inflows of stock index s
inflows(p::AbstractStockAndFlowp,s) = incident(p,s,:d)
# return outflows of stock index s
outflows(p::AbstractStockAndFlowp,s) = incident(p,s,:u)

# return stock of flow f out from (upstream)
upstock(p::AbstractStockAndFlowp,f) = subpart(p,f,:u)
# return stock of flow f stream in (downstream)
downstock(p::AbstractStockAndFlowp,f) = subpart(p,f,:d)

# return the source of a link l, which is a stock
linkstock(p::AbstractStockAndFlowp,l) = subpart(p,l,:s)
# return the target of a link l, which is a flow
linkflow(p::AbstractStockAndFlowp,l) = subpart(p,l,:t)

ndelays(p::AbstractDelayStockAndFlowp) = nparts(p,:Delay)
delayname(p::AbstractDelayStockAndFlowp,d) = subpart(p,d,:delayname)
delayflow(p::AbstractDelayStockAndFlowp,d) = subpart(p,d,:df)
delaystock(p::AbstractDelayStockAndFlowp,d) = subpart(p,d,:ds)
delaylag(p::AbstractDelayStockAndFlowp,d) = subpart(p,d,:lag)
flowdelays(p::AbstractDelayStockAndFlowp,f) = incident(p,f,:df)
stockdelays(p::AbstractDelayStockAndFlowp,s) = incident(p,s,:ds)

# return stocks of flow f link to
flinks(p::AbstractStockAndFlowp,f) = subpart(p,incident(p,f,:t),:s)

_labelled_values(labels, values) = LVector(; [labels[i] => values[i] for i in eachindex(labels)]...)


# check the dependency of links of flow index f
checkfl(ps::AbstractStockAndFlowp, u, p, f) = begin
    s = flinks(ps,f)
    uslabel = map(x->sname(ps,x),s)
    usvalue = map(x->u[x],uslabel)
    # generate the labelled array only includes the stocks the flow linked to
    uf = _labelled_values(uslabel, usvalue)

    functionf = funcFlow(ps,f)
    namef = fname(ps,f)
    # check used but not linked stocks
    ftest(functionf, uf, p, namef)
    # check linked but not used stocks

    #TODO: what about the situation: the flow function simply return a value, but the flow has stocks linked to??
    # 1. check if a flow and stocks linked, but no stocks used in the function
#    if length(uslabel)>0
#      fmisstest(functionf, [], p, namef, uslabel)
#    end
    # 2. check at least 1 stock used in the flow function
    for sub_uslabel in _all_subsets(uslabel)
      length(sub_uslabel) == length(uslabel) && continue
      sub_usvalue = map(x->u[x],sub_uslabel)
      sub_uf = _labelled_values(sub_uslabel, sub_usvalue)
      fmisstest(functionf, sub_uf, p, namef, setdiff(uslabel, sub_uslabel))
    end
end

checkfl(ps::AbstractDelayStockAndFlowp, u, p, f) = begin
    current_labels = map(x -> sname(ps, x), flinks(ps, f))
    delayed_labels = map(x -> sname(ps, delaystock(ps, x)), flowdelays(ps, f))

    current_values = map(x -> u[x], current_labels)
    delayed_values = map(x -> u[x], delayed_labels)

    uf = _labelled_values(current_labels, current_values)
    uhf = _labelled_values(delayed_labels, delayed_values)

    functionf = funcFlow(ps, f)
    namef = fname(ps, f)

    ftest(functionf, uf, uhf, p, namef)

    for current_subset in _all_subsets(current_labels)
      for delayed_subset in _all_subsets(delayed_labels)
        if length(current_subset) == length(current_labels) && length(delayed_subset) == length(delayed_labels)
          continue
        end

        sub_uf = _labelled_values(current_subset, map(x -> u[x], current_subset))
        sub_uhf = _labelled_values(delayed_subset, map(x -> u[x], delayed_subset))
        omitted = vcat(setdiff(current_labels, current_subset), [_delay_label(label) for label in setdiff(delayed_labels, delayed_subset)])

        fmisstest(functionf, sub_uf, sub_uhf, p, namef, omitted)
      end
    end
end

# check the dependency of links of all flows
checkfls(ps::AbstractStockAndFlowp, u, p) = begin
    for f in 1:nf(ps)
      checkfl(ps, u, p, f)
    end
    "Great! Links dependency check passed!"
end

checkfls(ps::AbstractDelayStockAndFlowp, u, p) = begin
    for f in 1:nf(ps)
      if isempty(flowdelays(ps, f))
        invoke(checkfl, Tuple{AbstractStockAndFlowp, typeof(u), typeof(p), typeof(f)}, ps, u, p, f)
      else
        checkfl(ps, u, p, f)
      end
    end
    "Great! Links dependency check passed!"
end



# take (F: stock and flow diagram with attributes) and return ODEs of the dynamical system
# Note: ϕ: functions of flows are simply an attribute in F
vectorfield(ps::AbstractStockAndFlowp) = begin
  # return ODEs
  ϕ=funcFlows(ps)
  f(du,u,p,t) = begin
    for i in 1:ns(ps)
#      println(i)
      du[sname(ps, i)] = 0
#      println("in")
      for m in 1:length(inflows(ps,i))
#        println(fname(ps,inflows(ps,i)[m]))
        du[sname(ps, i)] = du[sname(ps, i)] + valueat(ϕ[fname(ps,inflows(ps,i)[m])],u,p,t)
      end
#      println("out")
      for n in 1:length(outflows(ps,i))
#        println(fname(ps,outflows(ps,i)[n]))
        du[sname(ps, i)] = du[sname(ps, i)] - valueat(ϕ[fname(ps,outflows(ps,i)[n])],u,p,t)
      end      
    end
    return du
  end
  return f
end

delayfield(ps::AbstractStockAndFlowp) = begin
  vf = vectorfield(ps)
  f(du,u,h,p,t) = vf(du,u,p,t)
  return f
end

vectorfield(ps::AbstractDelayStockAndFlowp) = begin
  ndelays(ps) == 0 || throw(ArgumentError("model includes delays; use delayfield(ps) instead of vectorfield(ps)"))
  ϕ=funcFlows(ps)
  f(du,u,p,t) = begin
    for i in 1:ns(ps)
      du[sname(ps, i)] = 0
      for m in 1:length(inflows(ps,i))
        du[sname(ps, i)] = du[sname(ps, i)] + valueat(ϕ[fname(ps,inflows(ps,i)[m])],u,p,t)
      end
      for n in 1:length(outflows(ps,i))
        du[sname(ps, i)] = du[sname(ps, i)] - valueat(ϕ[fname(ps,outflows(ps,i)[n])],u,p,t)
      end
    end
    return du
  end
  return f
end

_history_value(h, p, t, idx, lag) = begin
  value = h(p, t - lag; idxs=idx)
  value isa AbstractArray ? only(value) : value
end

_delaystate(ps::AbstractDelayStockAndFlowp, flow_idx, h, p, t) = begin
  ds = flowdelays(ps, flow_idx)
  labels = map(d -> sname(ps, delaystock(ps, d)), ds)
  values = map(d -> _history_value(h, p, t, delaystock(ps, d), delaylag(ps, d)), ds)
  _labelled_values(labels, values)
end

delayfield(ps::AbstractDelayStockAndFlowp) = begin
  ϕ = funcFlows(ps)
  f(du,u,h,p,t) = begin
    flow_values = Vector{Any}(undef, nf(ps))
    for flow_idx in 1:nf(ps)
      flow_name = fname(ps, flow_idx)
      if isempty(flowdelays(ps, flow_idx))
        flow_values[flow_idx] = valueat(ϕ[flow_name], u, p, t)
      else
        flow_values[flow_idx] = valueat(ϕ[flow_name], u, _delaystate(ps, flow_idx, h, p, t), p, t)
      end
    end

    for stock_idx in 1:ns(ps)
      stock_name = sname(ps, stock_idx)
      du[stock_name] = 0
      for flow_idx in inflows(ps, stock_idx)
        du[stock_name] += flow_values[flow_idx]
      end
      for flow_idx in outflows(ps, stock_idx)
        du[stock_name] -= flow_values[flow_idx]
      end
    end
    return du
  end
  return f
end

Graph(p::AbstractStockAndFlowp, rd::String="LR") = begin
  stockNodes = [Node(string("$(sname(p, s))"), Attributes(:shape=>"square", :color=>"black", :style=>"filled", :fillcolor=>"#9ACEEB")) for s in 1:ns(p)]
  flowNodes = [Node(string("fn_$(fname(p, f))"), Attributes(:shape=>"invtriangle", :color=>"#9ACEEB", :style=>"filled", :label=>"", :width=>"0.1", :height=>"0.2")) for f in 1:nf(p)]

  # edges of flow
  edges_flows = map(1:nf(p)) do k
    flow_name=fname(p,k)
    stock_index_outfrom = upstock(p,k)
    stock_index_into = downstock(p,k)
    [Edge(["$(sname(p,stock_index_outfrom))", "fn_$flow_name"],Attributes(:label=>"", :labelfontsize=>"6", :color=>"black:invis:black", :arrowhead=>"none", :splines=>"ortho")),
     Edge(["fn_$flow_name", "$(sname(p,stock_index_into))"],Attributes(:label=>"$flow_name", :labelfontsize=>"6", :color=>"black:invis:black", :splines=>"ortho"))]
  end |> flatten |> collect

  # edges of links
  edges_links=map(1:nl(p)) do k
    flow_index=linkflow(p,k)
    stock_index=linkstock(p,k)
    [Edge(["$(sname(p, stock_index))", "fn_$(fname(p,flow_index))"])]
  end |> flatten |> collect

  stmts_nodes = vcat(stockNodes, flowNodes)
  stmts_edges = vcat(edges_flows,edges_links)
  stmts = vcat(stmts_nodes, stmts_edges)

  graph_attrs = Attributes(:rankdir=>rd)
  edge_attrs  = Attributes(:splines=>"ortho")

  g = Graphviz.Digraph("G", stmts; graph_attrs=graph_attrs, edge_attrs=edge_attrs)
  return g
end






























