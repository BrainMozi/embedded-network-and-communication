function [state,active,claimedX,leadV] = fault_lead_dynamics(t)
%#codegen
% Exogenous scenario actor: the BMW, not the Audi, owns the fault event.
% PreScan STATE input uses displacement relative to the BMW's initial pose.
persistent dx v previousT
if isempty(previousT),dx=0;v=0;previousT=t;end
dt=max(0,min(0.05,t-previousT));previousT=t;
if t<12
 a=1.8; if v>=16,a=0;end
else
 a=-7; if v<=0,a=0;end
end
vn=max(0,min(16,v+a*dt));dx=dx+(v+vn)*dt/2;v=vn;
active=t>=12;
claimedX=285+dx;
leadV=v;
state=[dx;0;0;v;0;0;0;0;0];
end
