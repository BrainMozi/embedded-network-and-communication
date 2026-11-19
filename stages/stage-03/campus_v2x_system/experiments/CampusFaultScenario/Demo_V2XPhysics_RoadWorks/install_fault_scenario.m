function install_fault_scenario()
% Build an event-driven two-car fault scenario from local, copied assets.
% BMW owns fault time/STATE; Audi gets only PreScan TIS + delivered DENM.
m='Demo_V2XPhysics_RoadWorks_cs';load_system([m '.slx']);
a=[m '/Audi_A8_1'];b=[m '/BMW_X5_1'];
% Legacy TIS demux: present only in cs snapshots inherited from the corridor era.
% On a freshly generated cs (pex no longer contains a TIS sensor) it is absent;
% install_fault_sensor_proxy rewires FaultSelectTIS to the ranging proxy instead.
tisDemux=[a '/TIS_1_StandardCoh_Demux'];
hasTIS=getSimulinkBlockHandle(tisDemux)>0;
assert(getSimulinkBlockHandle([b '/STATE_BMW_X5_1'])>0);
% The copied delay was initialized for the old x=-100 experiment.
set_param([a '/FeedbackDelay_1'],'InitialCondition','185');
rt=sfroot;
lead=[b '/FaultLeadDrive'];
add_block('simulink/User-Defined Functions/MATLAB Function',lead,'Position',[1200 450 1400 580]);
c=rt.find('-isa','Stateflow.EMChart','Path',lead);
c.Script=sprintf(['function [state,event,claimedX,leadV] = FaultLeadDrive(t)\n' ...
 '%%#codegen\n[state,event,claimedX,leadV]=fault_lead_dynamics(t);\nend\n']);
add_block('simulink/Sources/Clock',[b '/FaultClock'],'Position',[1080 460 1120 490]);
add_line(b,'FaultClock/1','FaultLeadDrive/1','autorouting','on');
replace_state_input(b,'STATE_BMW_X5_1','FaultLeadDrive/1');
for k=1:2
 names={'FaultEvent','FaultSenderX'};
 add_block('simulink/Sinks/Out1',[b '/' names{k}], ...
 'Port',num2str(k+1),'Position',[1550 520+55*k 1610 540+55*k]);
 add_line(b,['FaultLeadDrive/' num2str(k+1)],[names{k} '/1'],'autorouting','on');
end
logvar(b,'SELF_Demux/1','faultLeadTruthX',1710,520);
logvar(b,'SELF_Demux/10','faultLeadTruthV',1710,570);
logvar(b,'FaultLeadDrive/2','faultLeadEvent',1710,620);
rootLink=[m '/FaultDeliveredDENM'];
add_block('simulink/User-Defined Functions/MATLAB Function',rootLink, ...
 'Position',[1850 480 2100 630]);
c=rt.find('-isa','Stateflow.EMChart','Path',rootLink);
c.Script=sprintf(['function [valid,x,age,rx,txN,rxN] = FaultDeliveredDENM(t,event,senderX,linkMode)\n' ...
 '%%#codegen\n[valid,x,age,rx,txN,rxN]=fault_denmmodel(t,event,senderX,linkMode);\nend\n']);
add_block('simulink/Sources/Clock',[m '/FaultNetworkClock'], ...
 'Position',[1740 470 1780 500]);
add_block('simulink/Sources/Constant',[m '/FaultLinkMode'], ...
 'Value','0','Position',[1740 620 1790 640]);
add_line(m,'FaultNetworkClock/1','FaultDeliveredDENM/1','autorouting','on');
add_line(m,'BMW_X5_1/2','FaultDeliveredDENM/2','autorouting','on');
add_line(m,'BMW_X5_1/3','FaultDeliveredDENM/3','autorouting','on');
add_line(m,'FaultLinkMode/1','FaultDeliveredDENM/4','autorouting','on');
rootlog(m,'FaultDeliveredDENM/4','faultMsgReceived',2110,680);
rootlog(m,'FaultDeliveredDENM/5','faultTxTotal',2110,730);
rootlog(m,'FaultDeliveredDENM/6','faultRxTotal',2110,780);
ins={'FaultMsgValid','FaultMsgX','FaultMsgAge'};
for k=1:3
 add_block('simulink/Sources/In1',[a '/' ins{k}], ...
 'Port',num2str(k+3),'Position',[1100 1480+48*k 1140 1500+48*k]);
 add_line(m,['FaultDeliveredDENM/' num2str(k)],[ 'Audi_A8_1/' num2str(k+3)],'autorouting','on');
end
sel=[a '/FaultSelectTIS'];
add_block('simulink/User-Defined Functions/MATLAB Function',sel, ...
 'Position',[1260 1480 1440 1570]);
c=rt.find('-isa','Stateflow.EMChart','Path',sel);
c.Script=sprintf(['function [range,theta,targetId] = FaultSelectTIS(ranges,thetas,ids)\n' ...
 '%%#codegen\n[range,theta,targetId]=fault_select_tis(ranges,thetas,ids);\nend\n']);
if hasTIS
 add_line(a,'TIS_1_StandardCoh_Demux/2','FaultSelectTIS/1','autorouting','on');
 add_line(a,'TIS_1_StandardCoh_Demux/4','FaultSelectTIS/2','autorouting','on');
 add_line(a,'TIS_1_StandardCoh_Demux/6','FaultSelectTIS/3','autorouting','on');
end
for k=1:2
 ds={'RadarRangeDelay','RadarThetaDelay'};
 add_block('simulink/Discrete/Unit Delay',[a '/' ds{k}], ...
 'InitialCondition','0','SampleTime','0.01', ...
 'Position',[1460 1460+45*k 1500 1485+45*k]);
 add_line(a,['FaultSelectTIS/' num2str(k)],[ds{k} '/1'],'autorouting','on');
end
planner=[a '/FaultPredictivePlanner'];
add_block('simulink/User-Defined Functions/MATLAB Function',planner, ...
 'Position',[1550 1460 1780 1680]);
c=rt.find('-isa','Stateflow.EMChart','Path',planner);
c.Script=sprintf([ ...
 'function [state,a,mode,gap,leadV,source,pred] = FaultPredictivePlanner(t,x,y,z,v,r,theta,valid,msgX,msgAge)\n' ...
 '%%#codegen\n' ...
 '[a,mode,gap,leadV,source,pred]=fault_predictive_control(t,x,v,r,theta,valid,msgX,msgAge);\n' ...
 'vn=max(0,min(16,v+a*0.01));xn=x+0.005*(v+vn);\n' ...
 'state=[xn-185;y+1.75;z-0.55;vn;0;0;0;0;0];\n' ...
 'end\n']);
inputs={'CampusClock/1','FeedbackDelay_1/1','FeedbackDelay_2/1', ...
 'FeedbackDelay_3/1','FeedbackDelay_10/1','RadarRangeDelay/1', ...
 'RadarThetaDelay/1','FaultMsgValid/1','FaultMsgX/1','FaultMsgAge/1'};
% Confirm the velocity feedback delay block, not an assumed port number.
if getSimulinkBlockHandle([a '/FeedbackDelay_10'])<0
 inputs{5}='SELF_Demux/10';
end
for k=1:10
 add_line(a,inputs{k},['FaultPredictivePlanner/' num2str(k)],'autorouting','on');
end
replace_state_input(a,'STATE_Audi_A8_1','FaultPredictivePlanner/1');
logvar(a,'FeedbackDelay_1/1','faultEgoX',1890,1500);
logvar(a,'SELF_Demux/10','faultEgoV',1890,1540);
logvar(a,'FaultSelectTIS/1','faultRadarRange',1890,1580);
logvar(a,'FaultSelectTIS/3','faultRadarId',1890,1620);
logvar(a,'FaultMsgValid/1','faultMsgValid',1890,1660);
logvar(a,'FaultMsgX/1','faultMsgX',1890,1700);
logvar(a,'FaultPredictivePlanner/2','faultAccel',1890,1740);
logvar(a,'FaultPredictivePlanner/3','faultMode',1890,1780);
logvar(a,'FaultPredictivePlanner/4','faultObservedGap',1890,1820);
logvar(a,'FaultPredictivePlanner/6','faultSource',1890,1860);
save_system(m);disp('FAULT_SCENARIO_PLANNER_WIRED');
end
function replace_state_input(parent,state,source)
 h=get_param([parent '/' state],'PortHandles');
 old=get_param(h.Inport(1),'Line');if old~=-1,delete_line(old);end
 add_line(parent,source,[state '/1'],'autorouting','on');
end
function logvar(parent,source,varname,x,y)
 block=[parent '/Log_' varname];
 add_block('simulink/Sinks/To Workspace',block, ...
 'VariableName',varname,'SaveFormat','Structure With Time', ...
 'Position',[x y x+115 y+25]);
 add_line(parent,source,['Log_' varname '/1'],'autorouting','on');
end
function rootlog(m,source,varname,x,y)
 logvar(m,source,varname,x,y);
end
