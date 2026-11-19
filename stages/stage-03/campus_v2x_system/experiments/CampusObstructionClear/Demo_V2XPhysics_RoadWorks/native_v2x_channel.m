function [valid,rxEvent,pdr,rxTotal,latency] = native_v2x_channel(time,egoX,leadX,linkMode,obstructed)
%#codegen
% Simulink-owned DENM-91 broadcast model, independent of the unavailable
% licensed PreScan VNF plugin. Sender is a fixed fault car at leadX;
% receiver location comes from the PreScan self sensor in real time.
% 1 = effective range, 2 = distance-only loss, 3 = shadow sensitivity.
% Modes 2/3 are declared assumptions, NOT measurements or VNF outputs.
persistent lastSlot lastRx pendingReady seq count
if isempty(lastSlot)
    lastSlot = -1;lastRx=-1e6;pendingReady=-1;seq=8127;count=0;
end
rxEvent=false;latency=0.05;
d=max(0,leadX-egoX);
if linkMode==1
    pdr=double(d<=500);
else
    pdr=0.98*exp(-d/2000);
    if linkMode==3 && obstructed
        pdr=pdr*0.30;
    end
end
slot=floor(time*10+1e-6);
if slot>lastSlot
    lastSlot=slot;
    % V2V case opens when the stationary fault car is 100 m ahead
    % centre-to-centre (ego x=185, fault car x=285).
    if egoX>=185
        seq=mod(1664525*seq+1013904223,4294967296);
        if seq/4294967296<pdr
            pendingReady=time+latency;
        end
    end
end
if pendingReady>=0 && time+1e-8>=pendingReady
    pendingReady=-1;lastRx=time;count=count+1;rxEvent=true;
end
valid=(time-lastRx)<=0.3;
rxTotal=count;
end
