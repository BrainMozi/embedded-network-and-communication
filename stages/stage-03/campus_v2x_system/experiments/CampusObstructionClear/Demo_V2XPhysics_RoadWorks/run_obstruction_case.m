function run_obstruction_case(copyDir, caseName, pathMode, stopTime, obstrOn)
% Run one obstruction-scenario case in the given copy directory and export
% the raw log. The scene variant is asserted at run time through SchoolObstrOn
% (the install script cannot know which copy it ran in):
%   obstrOn=1 (CampusObstructionScenario, building at (20,18))
%   obstrOn=0 (CampusObstructionClear, building deleted from the pex)
% pathMode: 1 = relay via the parked witness at (110,30) (LOS-tested)
%           0 = direct road-level RSU at the zone sign (never blocked)
% Cases: o1_relay_blocked (moved copy, path 1)  -> beacon blocked in shadow
%        o3_direct       (moved copy, path 0)  -> building present, direct link
%        o2_relay_clear  (clear copy,  path 1) -> building removed, same relay code
if nargin<4, stopTime=40; end
if nargin<5, obstrOn=1; end
slx=fullfile(copyDir,'Demo_V2XPhysics_RoadWorks_cs.slx');
assert(~isempty(dir(slx)),'missing %s',slx);
if bdIsLoaded('Demo_V2XPhysics_RoadWorks_cs')
    close_system('Demo_V2XPhysics_RoadWorks_cs',0);
end
load_system(slx);
m='Demo_V2XPhysics_RoadWorks_cs';
a=[m '/Audi_A8_1'];
set_param([a '/SchoolStrategy'],'Value','0');    % new policy
set_param([a '/SchoolInfoMode'],'Value','1');    % map arrives via V2X beacon
set_param([a '/SchoolCruiseMps'],'Value','16');
set_param([a '/SchoolBeaconPath'],'Value',num2str(pathMode));
set_param([a '/SchoolObstrOn'],'Value',num2str(obstrOn));   % 1=moved copy, 0=clear copy
set_param([a '/FaultCar_X'],'Value','2000');     % silent DENM channel, as in school runs
s=sim(m,'StopTime',num2str(stopTime));
assert(isempty(s.ErrorMessage),'PreScan-Simulink failed: %s',s.ErrorMessage);
t =s.get('prescanEgoX').time(:);
x =s.get('prescanEgoX').signals.values(:);
v =s.get('prescanEgoSpeed').signals.values(:);
an=s.get('schoolAccel').signals.values(:);
md=s.get('schoolMode').signals.values(:);
vl=s.get('schoolLimit').signals.values(:);
vt=s.get('schoolTarget').signals.values(:);
xb=s.get('schoolXb').signals.values(:);
mk=s.get('schoolMapOK').signals.values(:);
ao=s.get('campusAccel').signals.values(:);
ph=s.get('campusPhase').signals.values(:);
bb=s.get('beaconBlocked').signals.values(:);
bf=s.get('beaconFirstRx').signals.values(:);
n=min([numel(t),numel(x),numel(v),numel(an),numel(md),numel(vl),numel(vt),numel(xb),numel(mk),numel(ao),numel(ph),numel(bb),numel(bf)]);
T=table(t(1:n),x(1:n),v(1:n),an(1:n),md(1:n),vl(1:n),vt(1:n),xb(1:n),mk(1:n),ao(1:n),ph(1:n),bb(1:n),bf(1:n), ...
 'VariableNames',{'time','x','v','a_new','mode','v_limit','v_target','x_believed','map_ok','a_old','phase_old','beacon_blocked','beacon_first_rx'});
out='results_obstruction_scenario';
if ~exist(out,'dir'), mkdir(out); end
writetable(T,fullfile(out,sprintf('obstr_%s.csv',caseName)));
fprintf('OBSTR_CASE_DONE %s rows=%d xend=%.2f vend=%.3f firstRx=%.3f\n', ...
    caseName,n,x(n),v(n),bf(n));
end
