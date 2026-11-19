function [firstRxT, blockedNow] = obstruction_beacon_channel(t, egoX, obstrOn, pathMode)
%#codegen
% School-zone limit beacon. The zone limit reaches the ego only through this
% channel (SchoolInfoMode=1); the SchoolPlanner receives the beacon's first
% delivery time as its mapLateT input, so mapOK turns true at the first
% successful packet and the controller behaviour is exactly the s-case
% timing semantics already verified in the school scenario.
%
% Physical setup (obstruction copies, 2026-11-04 scenery fix):
%   beacon  : parked witness vehicle at (110, 30)  [off-road, north]
%   ego     : (egoX, -1.75)                          [lane centre, WORLD frame]
%   occluder: two TerracedHouses row north of the road, centres (70,28.9)
%             and (82.5,28.9), size 22.84 x 12.90 each, union footprint
%             x[58.58,93.92] y[22.45,35.35]  (from the pex; road north
%             edge y=20, clearance 2.45 m). Replaces the old on-road
%             OfficeBrownTall1 rect (20,18); Liang-Barsky shadow window
%             preserved: blocked iff egoX < 42.3 (verified 42.29,
%             occluder_newpos_check.py).
%
% Channel model (same parameters as the fault DENM link):
%   10 Hz slots, 95% per-slot delivery, 50 ms latency.
%
% pathMode = 1 : relay  - LOS test against the occluder row footprint.
%                With obstrOn=1 the ego sits in the row's RF shadow for
%                egoX < 42.3 (Liang-Barsky: blocked iff x@ry0 < rx1 and
%                x@ry1 > rx0), i.e. the whole approach plus the first 42 m
%                of the zone.
%                With obstrOn=0 (building deleted from the scene) the test
%                is skipped and the link is never blocked.
% pathMode = 0 : direct - road-level RSU at the zone sign. A road-parallel
%                link (both endpoints near y=-1.75..-8) cannot be obstructed
%                by a roadside building north of y=6.9; verified
%                geometrically, no LOS test applied.
persistent lastSlot pendT firstRx
if isempty(lastSlot)
    lastSlot=-1; pendT=1e6; firstRx=1e6;
end
% register a pending delivery once its latency has elapsed
if t>=pendT && firstRx>1e5
    firstRx=pendT;
end
if obstrOn>0.5 && pathMode>0.5
    blockedNow=segRect(egoX,-1.75,110.0,30.0,58.58,93.92,22.45,35.35);
else
    blockedNow=false;
end
slot=floor(t*10);
if slot>lastSlot
    lastSlot=slot;
    if ~blockedNow && firstRx>1e5
        % deterministic per-slot pseudo-random delivery (no rand state)
        r=abs(sin(slot*12.9898+78.233)*43758.5453);
        r=r-floor(r);
        if r<0.95
            pendT=slot*0.1+0.05;
        end
    end
end
firstRxT=firstRx;
end

function hit=segRect(x1,y1,x2,y2,rx0,rx1,ry0,ry1)
% Liang-Barsky segment-rectangle intersection test
dx=x2-x1; dy=y2-y1;
t0=0.0; t1=1.0; hit=false;
p=[-dx;dx;-dy;dy];
q=[x1-rx0; rx1-x1; y1-ry0; ry1-y1];
for k=1:4
    if p(k)==0
        if q(k)<0, return; end
    else
        r=q(k)/p(k);
        if p(k)<0
            if r>t1, return; end
            if r>t0, t0=r; end
        else
            if r<t0, return; end
            if r<t1, t1=r; end
        end
    end
end
hit=(t0<=t1);
end
