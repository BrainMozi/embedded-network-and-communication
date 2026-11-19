function [range,theta,targetId] = fault_range_proxy(t,egoX,egoY,leadX,leadY,mode)
%#codegen
% Declared *Simulink sensor proxy*, NOT native PreScan TIS output.
% World inputs come from the two PreScan SELF sensors and must terminate
% inside this module. Audi's controller gets only range/bearing/target ID.
persistent lastSlot heldRange heldTheta heldId
if isempty(lastSlot),lastSlot=-1;heldRange=0;heldTheta=0;heldId=0;end
slot=floor(t*10+1e-7); % 10 Hz causal sample/hold
if slot>lastSlot
 lastSlot=slot;
 dx=leadX-egoX;dy=leadY-egoY;
 angle=atan2(dy,dx)*180/pi;
 visible=dx>0 && dx<155 && abs(angle)<4.5;
 if mode==1 && t>=12,visible=false;end
 if mode==3 && t>=11.8 && t<13.5,visible=false;end
 if visible
  % Sensor origin is the Audi bumper; target is the BMW rear bumper.
  heldRange=max(0,dx-5+0.03*sin(4*t));
  heldTheta=angle;heldId=95;
  if mode==2 && t>=12 && t<13,heldRange=heldRange+25;end
 else
  heldRange=0;heldTheta=0;heldId=0;
 end
end
range=heldRange;theta=heldTheta;targetId=heldId;
end
