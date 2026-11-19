function install_obstruction_scenario()
% Wire the school-zone-limit beacon channel into an obstruction copy.
% Preconditions: the copy was CLI-rebuilt from its (modified) pex, so
% install_school_scenario() must run FIRST (it is idempotent) to restore the
% school controller blocks; this script then replaces the artificial
% SchoolMapLateT constant by the beacon channel's first delivery time.
% Idempotent.
m='Demo_V2XPhysics_RoadWorks_cs'; load_system([m '.slx']);
a=[m '/Audi_A8_1'];
rt=sfroot;

%% 1) SchoolBeacon MATLAB Function
blk=[a '/SchoolBeacon'];
if getSimulinkBlockHandle(blk)<0
    add_block('simulink/User-Defined Functions/MATLAB Function',blk, ...
              'Position',[1450 1700 1700 1880]);
end
ch=rt.find('-isa','Stateflow.EMChart','Path',blk);
assert(~isempty(ch),'SchoolBeacon chart missing');
ch.Script=sprintf([ ...
'function [firstRxT, blockedNow] = SchoolBeacon(t,x,obstrOn,pathMode)\n' ...
'%%#codegen\n' ...
'[firstRxT,blockedNow]=obstruction_beacon_channel(t,x,obstrOn,pathMode);\n' ...
'end\n']);

%% 2) scene / path constants
specs={ ...
 'SchoolObstrOn','1',[1000 1550 1060 1570]; ...
 'SchoolBeaconPath','1',[1000 1600 1060 1620]};
for k=1:size(specs,1)
    cb=[a '/' specs{k,1}];
    if getSimulinkBlockHandle(cb)<0
        add_block('simulink/Sources/Constant',cb,'Value',specs{k,2}, ...
                  'Position',specs{k,3});
    end
end

%% 3) rewire SchoolPlanner mapLateT (port 8): constant -> beacon firstRxT
try, delete_line(a,'SchoolMapLateT/1','SchoolPlanner/8'); end
try, add_line(a,'SchoolBeacon/1','SchoolPlanner/8','autorouting','on'); end
ph=get_param([a '/SchoolPlanner'],'PortHandles');
ln=get_param(ph.Inport(8),'Line');
assert(ln~=-1,'SchoolPlanner port 8 unwired');
srcName=get_param(get_param(ln,'SrcBlockHandle'),'Name');
assert(strcmp(srcName,'SchoolBeacon'),'SchoolPlanner mapLateT not fed by SchoolBeacon (src=%s)',srcName);

%% 3b) wire SchoolBeacon inputs: t & ego world x (mirror planner sources), obstrOn, pathMode
% generate_all may have grounded unwired inputs (Ground_2..5): force-rewire,
% do not trust existing lines.
phB=get_param(blk,'PortHandles');
for k=1:2
    ln2=get_param(ph.Inport(k),'Line');
    assert(ln2~=-1,'SchoolPlanner input %d unwired; cannot mirror',k);
    sp=get_param(ln2,'SrcPortHandle');
    lnB=get_param(phB.Inport(k),'Line');
    if lnB~=-1, delete_line(a,get_param(lnB,'SrcPortHandle'),get_param(lnB,'DstPortHandle')); end
    add_line(a,sp,phB.Inport(k));
end
phOb=get_param([a '/SchoolObstrOn'],'PortHandles');
phPa=get_param([a '/SchoolBeaconPath'],'PortHandles');
for k=1:2
    dst=phB.Inport(k+2); src=phOb.Outport(1);
    if k==2, src=phPa.Outport(1); end
    lnB=get_param(dst,'Line');
    if lnB~=-1, delete_line(a,get_param(lnB,'SrcPortHandle'),get_param(lnB,'DstPortHandle')); end
    add_line(a,src,dst);
end
expSrc={'CampusClock','FeedbackDelay_1','SchoolObstrOn','SchoolBeaconPath'};
for k=1:4
    lnB=get_param(phB.Inport(k),'Line');
    assert(lnB~=-1,'SchoolBeacon input %d unwired',k);
    sbn=get_param(get_param(lnB,'SrcBlockHandle'),'Name');
    if k==2
        ln2=get_param(ph.Inport(2),'Line');
        expName=get_param(get_param(ln2,'SrcBlockHandle'),'Name');
    else
        expName=expSrc{k};
    end
    assert(strcmp(sbn,expName),'SchoolBeacon input %d fed by %s, expected %s',k,sbn,expName);
end

%% 4) beacon logs
logSpecs={'beaconFirstRx',1,1720; 'beaconBlocked',2,1760};
for k=1:size(logSpecs,1)
    nm=logSpecs{k,1}; lb=[a '/' nm];
    if getSimulinkBlockHandle(lb)<0
        add_block('simulink/Sinks/To Workspace',lb, ...
            'VariableName',nm,'SaveFormat','Structure With Time', ...
            'Position',[1750 logSpecs{k,3} 1950 logSpecs{k,3}+30]);
    end
    try, add_line(a,sprintf('SchoolBeacon/%d',logSpecs{k,2}),[nm '/1'],'autorouting','on'); end
end
save_system(m);
fprintf('OBSTR_SCENARIO_INSTALLED obstrOn=%s path=%s\n', ...
    get_param([a '/SchoolObstrOn'],'Value'), get_param([a '/SchoolBeaconPath'],'Value'));
end
