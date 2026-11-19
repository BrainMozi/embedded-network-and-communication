function install_school_scenario()
% Wire the school-zone controller into the corridor-base copy.
% Adds: SchoolPlanner (new policy), SchoolStrategy switch (old vs new),
% injection constants and per-signal logs. Idempotent.
m='Demo_V2XPhysics_RoadWorks_cs'; load_system([m '.slx']);
a=[m '/Audi_A8_1'];
rt=sfroot;

%% 1) patch CampusDrive chart with a flying-start preamble (S1 counterfactual)
chart=rt.find('-isa','Stateflow.EMChart','Path',[a '/CampusDrive']);
assert(~isempty(chart),'CampusDrive chart missing');
if ~contains(chart.Script,'firstStep')
    chart.Script=sprintf([ ...
    'function [state,accel,phase,gap] = CampusDrive(x,y,z,velocity,warning)\n' ...
    '%%#codegen\n' ...
    'persistent aPrevious firstStep\n' ...
    'if isempty(aPrevious), aPrevious=0; firstStep=1; end\n' ...
    'dt=0.01;\n' ...
    'if firstStep\n' ...
    '    firstStep=0;\n' ...
    '    velocity=16.0; %% flying start: enter segment already at cruise speed\n' ...
    'end\n' ...
    'faultReceived=(warning ~= 0);\n' ...
    '[accel,~,phase,gap,~]=campus_corridor_control(x,velocity,1,285,0,1, ...\n' ...
    '    faultReceived,91,(x >= -100 && x < 110),1,30,aPrevious,dt);\n' ...
    'aPrevious=accel;\n' ...
    'vNext=max(0,velocity+accel*dt);\n' ...
    'xNext=x+0.5*(velocity+vNext)*dt;\n' ...
    'state=[xNext+100;y+1.75;z-0.55;vNext;0;0;0;0;0];\n' ...
    'end\n']);
    fprintf('CampusDrive patched with flying start\n');
end

%% 2) SchoolPlanner MATLAB Function
planner=[a '/SchoolPlanner'];
if getSimulinkBlockHandle(planner)<0
    add_block('simulink/User-Defined Functions/MATLAB Function',planner, ...
              'Position',[1450 1400 1700 1620]);
end
ch=rt.find('-isa','Stateflow.EMChart','Path',planner);
assert(~isempty(ch),'SchoolPlanner chart missing');
ch.Script=sprintf([ ...
'function [state,a,mode,vLimit,vTarget,xb,mapOK] = SchoolPlanner(t,x,y,z,v,infoMode,vCruise,mapLateT)\n' ...
'%%#codegen\n' ...
'[state,a,mode,vLimit,vTarget,xb,mapOK]=school_zone_control(t,x,y,z,v,infoMode,vCruise,mapLateT);\n' ...
'end\n']);

%% 3) constants
specs={ ...
 'SchoolStrategy','0',[1750 1500 1800 1520]; ...
 'SchoolInfoMode','0',[1000 1400 1050 1420]; ...
 'SchoolCruiseMps','16',[1000 1450 1050 1470]; ...
 'SchoolMapLateT','4.5',[1000 1500 1060 1520]};
for k=1:size(specs,1)
    blk=[a '/' specs{k,1}];
    if getSimulinkBlockHandle(blk)<0
        add_block('simulink/Sources/Constant',blk,'Value',specs{k,2}, ...
                  'Position',specs{k,3});
    end
end

%% 4) switch: old (u1) vs new (u2); control ~= 0 selects old
sw=[a '/SchoolCtrlSwitch'];
if getSimulinkBlockHandle(sw)<0
    add_block('simulink/Signal Routing/Switch',sw, ...
              'Criteria','u2 ~= 0','Position',[1780 1180 1810 1240]);
end
% rewire the state line through the switch
ph=get_param([a '/STATE_Audi_A8_1'],'PortHandles');
oldLine=get_param(ph.Inport(1),'Line');
if oldLine~=-1
    src=get_param(get_param(oldLine,'SrcBlockHandle'),'Name');
    if strcmp(src,'CampusDrive')
        delete_line(a,'CampusDrive/1','STATE_Audi_A8_1/1');
    end
end
% CampusLog follows the active controller
cl=get_param([a '/CampusLog'],'PortHandles');
clLine=get_param(cl.Inport(1),'Line');
if clLine~=-1
    src=get_param(get_param(clLine,'SrcBlockHandle'),'Name');
    if strcmp(src,'CampusDrive')
        delete_line(a,'CampusDrive/1','CampusLog/1');
    end
end
if getSimulinkBlockHandle(sw)>0
    % Switch control input is the MIDDLE port: SchoolStrategy 1 = old (u1),
    % 0 = new (u3, bottom)
    try, add_line(a,'CampusDrive/1','SchoolCtrlSwitch/1','autorouting','on'); end
    try, add_line(a,'SchoolStrategy/1','SchoolCtrlSwitch/2','autorouting','on'); end
    try, add_line(a,'SchoolPlanner/1','SchoolCtrlSwitch/3','autorouting','on'); end
    % output lines may already exist (re-install on a derived copy); tolerate
    try, add_line(a,'SchoolCtrlSwitch/1','STATE_Audi_A8_1/1','autorouting','on'); end
    try, add_line(a,'SchoolCtrlSwitch/1','CampusLog/1','autorouting','on'); end
    phSt=get_param([a '/STATE_Audi_A8_1'],'PortHandles');
    assert(~isempty(phSt.Inport(1)) && get_param(phSt.Inport(1),'Line')~=-1,'STATE input unwired');
end

%% 5) planner inputs
try, add_line(a,'CampusClock/1','SchoolPlanner/1','autorouting','on'); end
try, add_line(a,'FeedbackDelay_1/1','SchoolPlanner/2','autorouting','on'); end
try, add_line(a,'FeedbackDelay_2/1','SchoolPlanner/3','autorouting','on'); end
try, add_line(a,'FeedbackDelay_3/1','SchoolPlanner/4','autorouting','on'); end
try, add_line(a,'FeedbackDelay_10/1','SchoolPlanner/5','autorouting','on'); end
try, add_line(a,'SchoolInfoMode/1','SchoolPlanner/6','autorouting','on'); end
try, add_line(a,'SchoolCruiseMps/1','SchoolPlanner/7','autorouting','on'); end
try, add_line(a,'SchoolMapLateT/1','SchoolPlanner/8','autorouting','on'); end

%% 6) logs
logSpecs={ ...
 'schoolAccel',2,1450; 'schoolMode',3,1500; 'schoolLimit',4,1550; ...
 'schoolTarget',5,1600; 'schoolXb',6,1650; 'schoolMapOK',7,1700};
for k=1:size(logSpecs,1)
    nm=logSpecs{k,1}; blk=[a '/' nm];
    if getSimulinkBlockHandle(blk)<0
        add_block('simulink/Sinks/To Workspace',blk, ...
            'VariableName',nm,'SaveFormat','Structure With Time', ...
            'Position',[1750 logSpecs{k,3} 1950 logSpecs{k,3}+30]);
    end
    try, add_line(a,sprintf('SchoolPlanner/%d',logSpecs{k,2}),[nm '/1'],'autorouting','on'); end
end
save_system(m);
fprintf('SCHOOL_SCENARIO_INSTALLED strategy=%s info=%s cruise=%s late=%s\n', ...
    get_param([a '/SchoolStrategy'],'Value'), get_param([a '/SchoolInfoMode'],'Value'), ...
    get_param([a '/SchoolCruiseMps'],'Value'), get_param([a '/SchoolMapLateT'],'Value'));
end
