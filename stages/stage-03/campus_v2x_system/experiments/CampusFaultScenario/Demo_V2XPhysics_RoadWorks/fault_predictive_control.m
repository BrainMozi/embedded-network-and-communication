function [a,mode,gap,leadV,source,predictedMin] = fault_predictive_control( ...
    t,x,v,radarRange,radarTheta,msgValid,msgX,msgAge)
%#codegen
% Ego-only longitudinal policy. No BMW SELF, event time, or channel PDR input.
% Simulink forward-range proxy and received DENM are observations, not ground truth.
% Receding-horizon search: 51 acceleration candidates x 30 steps (6 s).
% Infeasible solutions fall back to max available braking; never silently
% claim safety when both observation sources fail.
persistent prevRange prevTime lastSeen filtLeadV prevLeadV lastPlan aHeld confirmedHazard lastWarning
if isempty(lastPlan)
 prevRange=-1;prevTime=-1;lastSeen=-1;filtLeadV=0;
 prevLeadV=0;lastPlan=-1;aHeld=0;confirmedHazard=false;lastWarning=-1e6;
end
radarOK=isfinite(radarRange) && radarRange>0.2 && radarRange<149.5 && ...
 isfinite(radarTheta) && abs(radarTheta)<12;
msgOK=msgValid && isfinite(msgX) && msgAge>=0 && msgAge<0.60 && ...
 msgX>x-8 && msgX<x+160;
% Sender position is only a claim. When a forward observation exists,
% inconsistent reports lose authority; do not treat packet receipt as truth.
if msgOK && radarOK
 claimedGap=msgX-x-5;
 if abs(claimedGap-radarRange)>max(8,1+msgAge*max(v,5))
  msgOK=false;
 end
end
source=double(radarOK)+2*double(msgOK);
gap=150;leadV=16;
radarBrake=false;
if radarOK
 gap=radarRange;
 if lastSeen<0
   filtLeadV=v;
 elseif abs(radarRange-prevRange)>1e-5 && t>prevTime+1e-5
   rawLeadV=max(0,min(25,v+(radarRange-prevRange)/(t-prevTime)));
   prevLeadV=filtLeadV;
   filtLeadV=0.55*filtLeadV+0.45*rawLeadV;
   radarBrake=(prevLeadV-filtLeadV)/(t-prevTime)>1.5;
 end
 if abs(radarRange-prevRange)>1e-5 || prevRange<0
    prevRange=radarRange;prevTime=t;
 end
 lastSeen=t;leadV=max(0,filtLeadV);
elseif msgOK
 % Received x is sender-claimed; subtract combined half lengths and inflate
 % uncertainty below. No direct access to the lead vehicle's true state.
 gap=max(0,msgX-x-5.0);
 leadV=0; % conservative prediction when physical lead speed is unavailable
elseif lastSeen>=0 && t-lastSeen<0.8
 gap=max(0,prevRange-max(0,v-filtLeadV)*(t-lastSeen));
 leadV=max(0,filtLeadV-7*(t-lastSeen));
end
if msgOK,lastWarning=t;end
if radarBrake || (radarOK && v-leadV>2.0 && gap<90)
 confirmedHazard=true;
end
% A lone warning with a steady observed lead is provisional; without
% corroboration it times out instead of permanently latching a false alarm.
hazardSeen=confirmedHazard || (t-lastWarning<0.8);
mode=0;
if hazardSeen
 mode=1;
 if radarOK && ~msgOK,mode=2;end
elseif ~radarOK && ~msgOK && t>0.5
 mode=4; % loss of both inputs is not a 'safe' normal-cruise condition
end
% At an observed standstill, small proxy-range noise must not repeatedly
% trigger the infeasible-trajectory emergency brake. Hold the stopped
% vehicle while the front object remains observed at a positive gap.
if hazardSeen && radarOK && v<0.5 && leadV<0.5 && gap>5.6
 % A real low-speed parking stop: reduce remaining velocity instead of
 % free-coasting into the safety margin and then issuing -6 m/s^2 spikes.
 aHeld=-min(2.0,v/0.15);a=aHeld;mode=5;predictedMin=gap-5;return
end
if mode==4 && v<0.05
 aHeld=0;a=0;predictedMin=gap-5;return
end
% Plan only at 10 Hz, but apply the chosen command continuously at 100 Hz.
if lastPlan<0 || t-lastPlan>=0.099
 lastPlan=t;
 best=1e15;bestA=-6;feasible=false;
 dt=0.2;H=30;
 if mode==0,vGoal=16;else,vGoal=0;end
 if mode==4, vGoal=0;end
 for j=0:50
  ac=-6.0+0.15*j; % [-6,1.5] m/s^2, deterministic candidate grid
  ve=max(0,v);vl=max(0,leadV);d=gap;
  minSlack=1e5;cost=0;valid=true;
  for k=1:H
   newVe=max(0,min(16,ve+ac*dt));
   if mode>=1 && mode<=3, al=-7;else,al=0;end
   newVl=max(0,vl+al*dt);
   d=d+0.5*((vl+newVl)-(ve+newVe))*dt;
   % Immediate clearance + actuation lag + conservative stop-distance
   % difference. Confidence margin grows without direct radar support.
   uncertainty=0.8;
   if ~radarOK,uncertainty=5.0+0.25*v;end
   safety=5+uncertainty+0.30*newVe+max(0,newVe^2/12-newVl^2/14);
   slack=d-safety;
   minSlack=min(minSlack,slack);
   if slack<0,valid=false;end
   if mode==0
     cost=cost+0.10*(newVe-16)^2+0.001*ac^2;
   else
     cost=cost+0.02*(newVe-vGoal)^2+0.003*ac^2;
   end
   ve=newVe;vl=newVl;
  end
  if mode~=0
   cost=cost+0.10*max(d-5,0)^2+3*ve^2;
  end
  cost=cost+0.05*(ac-aHeld)^2;
  if valid && cost<best
    best=cost;bestA=ac;feasible=true;
  end
 end
 if ~feasible && radarOK
  mode=3;bestA=-6;
 end
 if mode==4 && ~radarOK && ~msgOK,bestA=-2.5;end
 % Slope limit for ordinary planning; safety fallback is intentionally
 % allowed to override comfort when no feasible predicted trajectory exists.
 if mode~=3
  bestA=max(aHeld-0.6,min(aHeld+0.6,bestA));
 end
 aHeld=bestA;
end
a=aHeld;
% Log an interpretable one-step projected clearance; offline verification
% uses separately logged BMW SELF ground truth, never passed into this file.
predictedMin=gap-0.3*v-max(0,v^2/12-leadV^2/14)-5;
end
