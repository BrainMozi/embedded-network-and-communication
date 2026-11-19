function [state,a,mode,vLimit,vTarget,xb,mapOK] = school_zone_control(t,x,y,z,v,infoMode,vCruise,mapLateT)
%#codegen
% School-zone speed policy for the CampusSchoolScenario copy.
%
% Map data is a DECLARED scene input read from the road network (sign
% plates A01030 at x=0 and A01060 at x=110, ego lane centre y=-1.75):
% zone [0,110) m limited to 30 km/h, elsewhere 60 km/h. The controller
% does NOT script a brake trigger at a fixed x: the entry braking point
% is recomputed every step from current speed, a comfort deceleration
% bound (2.5 m/s^2), a 0.3 s actuation lag and a 5 m position margin.
% Derivation and assumptions: school_scenario_design.md.
%
% infoMode (test injection, decision side only):
%   0 nominal map and positioning
%   1 speed map unavailable for t < mapLateT (late/lost map info)
%   2 positioning bias: believed position = true position - 15 m
%     (belief BEHIND truth is the dangerous direction; a belief ahead of
%     truth only makes the controller act earlier, i.e. conservative)
% The bias changes only the decision inputs; actuation always uses the
% true self state reported by the PreScan SELF sensor.
%
% mode codes: 0 cruise, 1 in-zone hold, 2 comfort approach braking,
% 3 map unavailable, 6 forced braking (comfort infeasible; may still
% violate the entry limit if even aBrake cannot comply - reported, not
% hidden).

persistent aPrev firstStep
if isempty(aPrev), aPrev=0; firstStep=1; end
dt=0.01;
% explicit output preallocation: fixes output size/type inference in the
% MATLAB Function block (mixed-width outputs otherwise confuse the update)
state=zeros(9,1); a=0; mode=0; vLimit=0; vTarget=0; xb=0; mapOK=0;
zoneStart=0; zoneEnd=110;
vIn=30/3.6; vOut=60/3.6;
aComfort=2.5; aAccel=1.8; aBrake=6.0;
tLag=0.3; posMargin=5.0; jerkMax=2.5;

% --- beliefs (decision side only) ---
bias=0.0;
if infoMode==2, bias=-15.0; end
xb=x+bias;
mapOK = double(~(infoMode==1 && t<mapLateT));

if mapOK
    if xb<zoneStart
        vLimit=vCruise; inZone=false;
    elseif xb<zoneEnd
        vLimit=vIn; inZone=true;
    else
        vLimit=vOut; inZone=false;
    end
else
    vLimit=vCruise; inZone=false;
end

% --- target speed and braking mode ---
if ~mapOK
    vTarget=vCruise; mode=3;
elseif inZone
    vTarget=vIn; mode=1;
elseif xb<zoneStart
    dRem=zoneStart-xb;
    dComfort=(v^2-vIn^2)/(2*aComfort)+v*tLag+posMargin;
    if dRem>dComfort
        vTarget=min(vLimit,vCruise); mode=0;
    else
        % Track the decel required to reach vIn at the zone edge (lag only;
        % posMargin belongs to the decision point, not the decel). Ideal
        % tracking keeps aReq constant, so mode 6 fires only when comfort
        % is genuinely infeasible, not from profile-tracking lag.
        aReq=(v^2-vIn^2)/(2*max(dRem-v*tLag,0.5));
        if aReq<=aComfort
            vTarget=max(vIn,sqrt(max(v^2-2*aComfort*max(dRem-v*tLag,0),vIn^2)));
            mode=2;
        else
            vTarget=vIn; mode=6;
        end
    end
else
    vTarget=vOut; mode=0;
end

% --- acceleration command ---
% Unified slew limiter: comfort band 2.5 m/s^3; mode 6 (comfort genuinely
% infeasible) uses a declared 12 m/s^3 emergency band instead of a step.
% Mode-2 commands 15%% above the instantaneous required decel so tracking
% and estimation lag cannot let aReq drift past aComfort and flip a nominal
% run into the emergency branch.
slew=jerkMax;
if mode==2
    aReq2=(v^2-vIn^2)/(2*max(zoneStart-xb-v*tLag,0.5));
    a=-min(1.15*aReq2,aComfort);
    a=max(-aComfort,min(0,a));
elseif mode==6
    % safety override: jerk band widened, target is the required decel
    slew=12.0;
    vTarget=vIn;
    aReq=(v^2-vIn^2)/(2*max(zoneStart-xb-v*tLag,0.5));
    a=-min(aReq,aBrake);
else
    a=0.8*(vTarget-v);
    a=max(-aComfort,min(aAccel,a));
end
a=max(aPrev-slew*dt,min(aPrev+slew*dt,a));
aPrev=a;

% --- flying start: enter the segment already at cruise speed ---
% The ego starts at the segment boundary x=-100; a standing start with
% aAccel=1.8 would still be accelerating inside the school-zone approach
% and could not test the approach-speed policy at all. The first step
% commands the cruise speed directly (equivalence documented in the
% design note); all subsequent steps integrate normally from SELF.
if firstStep
    firstStep=0;
    vNext=vCruise;
    xNext=x;
else
    vNext=max(0,v+a*dt);
    xNext=x+0.5*(v+vNext)*dt;
end
state=[xNext+100;y+1.75;z-0.55;vNext;0;0;0;0;0];
end
