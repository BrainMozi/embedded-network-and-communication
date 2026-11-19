function install_fault_sensor_proxy()
% Restore an observable forward range on systems where native TIS federate
% does not initialize. The BMW SELF input is INSIDE the sensor model only.
m='Demo_V2XPhysics_RoadWorks_cs';load_system([m '.slx']);
a=[m '/Audi_A8_1'];b=[m '/BMW_X5_1'];rt=sfroot;
assert(getSimulinkBlockHandle([a '/FaultPredictivePlanner'])>0,'Fault planner missing');
assert(getSimulinkBlockHandle([a '/TIS_1'])<0,'Native TIS still present');
outs={b,'FaultTruthX',4,'SELF_Demux/1';b,'FaultTruthY',5,'SELF_Demux/2'; ...
      a,'FaultSensorEgoX',2,'SELF_Demux/1';a,'FaultSensorEgoY',3,'SELF_Demux/2'};
for k=1:size(outs,1)
 p=outs{k,1};name=outs{k,2};port=outs{k,3};src=outs{k,4};
 add_block('simulink/Sinks/Out1',[p '/' name],'Port',num2str(port), ...
 'Position',[1980 600+42*k 2060 625+42*k]);
 add_line(p,src,[name '/1'],'autorouting','on');
end
sensor=[m '/FaultRadarProxy'];
add_block('simulink/User-Defined Functions/MATLAB Function',sensor, ...
 'Position',[1900 900 2150 1040]);
c=rt.find('-isa','Stateflow.EMChart','Path',sensor);
c.Script=sprintf([ ...
 'function [range,theta,id] = FaultRadarProxy(t,egoX,egoY,leadX,leadY,mode)\n' ...
 '%%#codegen\n[range,theta,id]=fault_range_proxy(t,egoX,egoY,leadX,leadY,mode);\nend\n']);
add_block('simulink/Sources/Constant',[m '/FaultRadarMode'], ...
 'Value','0','Position',[1770 1050 1820 1070]);
rootIn={'FaultNetworkClock/1','Audi_A8_1/2','Audi_A8_1/3', ...
        'BMW_X5_1/4','BMW_X5_1/5','FaultRadarMode/1'};
for k=1:6,add_line(m,rootIn{k},['FaultRadarProxy/' num2str(k)],'autorouting','on');end
names={'ProxyRange','ProxyTheta','ProxyId'};ports=[2,3,7];
for k=1:3
 add_block('simulink/Sources/In1',[a '/' names{k}], ...
 'Port',num2str(ports(k)),'Position',[1270 1970+40*k 1320 1990+40*k]);
 add_line(m,['FaultRadarProxy/' num2str(k)], ...
 ['Audi_A8_1/' num2str(ports(k))],'autorouting','on');
 h=get_param([a '/FaultSelectTIS'],'PortHandles');
 old=get_param(h.Inport(k),'Line');if old~=-1,delete_line(old);end
 add_line(a,[names{k} '/1'],['FaultSelectTIS/' num2str(k)],'autorouting','on');
end
save_system(m);disp('FAULT_SENSOR_PROXY_WIRED_ONLY_NO_TIS');
end
