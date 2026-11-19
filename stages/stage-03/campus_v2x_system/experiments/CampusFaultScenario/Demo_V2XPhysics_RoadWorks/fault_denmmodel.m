function [valid,claimedX,age,rxEvent,txTotal,rxTotal] = fault_denmmodel(t,event,senderX,linkMode)
%#codegen
% Simulink-owned DENM-91 link: BMW event is the transmitter-side input;
% Audi sees only delivered packets, not the event or sender's SELF truth.
% mode 0 nominal 50 ms / 95%% delivery; 1 complete outage;
% mode 2 350 ms delay; 3 inaccurate +50 m location claim;
% mode 4 a spurious warning t=8..8.5 s, then genuine event from t=12.
persistent slot lastRx lastTx lastX tx rx qTime qTx qX seed
if isempty(slot)
 slot=-1;lastRx=-1e6;lastTx=-1e6;lastX=0;tx=0;rx=0;
 qTime=-ones(16,1);qTx=zeros(16,1);qX=zeros(16,1);seed=8127;
end
rxEvent=false;
newSlot=floor(t*10+1e-6);
if newSlot>slot
 slot=newSlot;
 if event || (linkMode==4 && t>=8 && t<8.5)
  tx=tx+1;seed=mod(1664525*seed+1013904223,4294967296);
  if linkMode~=1 && seed/4294967296<0.95
   latency=0.05;if linkMode==2,latency=0.35;end
   for k=1:16
    if qTime(k)<0
      qTime(k)=t+latency;qTx(k)=t;qX(k)=senderX;
      if linkMode==3,qX(k)=senderX+50;end
      break
    end
   end
  end
 end
end
for k=1:16
 if qTime(k)>=0 && t+1e-8>=qTime(k)
  lastRx=t;lastTx=qTx(k);lastX=qX(k);rx=rx+1;rxEvent=true;
  qTime(k)=-1;
 end
end
valid=t-lastRx<=0.50;
claimedX=lastX;
age=max(0,t-lastTx);
txTotal=tx;rxTotal=rx;
end
